# frozen_string_literal: true

RSpec.describe DiscourseUnhandledTagger::TopicStateController do
  fab!(:admin)
  fab!(:user)
  fab!(:topic, :topic_with_op)
  fab!(:other_tag, :tag)
  fab!(:tag) { Fabricate(:tag, name: "needs-help") }

  before do
    SiteSetting.tagging_enabled = true
    SiteSetting.unhandled_tag = tag.name
    SiteSetting.unhandled_tagger_resolved_enabled = true
    topic.tags << [tag, other_tag]
  end

  def set_state(state, target = topic)
    put "/unhandled-tagger/#{target.id}.json", params: { state: }
  end

  describe "#update" do
    before { sign_in(admin) }

    it "keeps a resolved topic out of the queue across new replies until staff change its state" do
      TopicUser.change(
        admin.id,
        topic.id,
        last_read_post_number: 1,
        notification_level: TopicUser.notification_levels[:regular],
      )
      set_state("resolved")
      expect(response.status).to eq(200)
      expect(response.parsed_body["tags"].pluck("name")).to eq([other_tag.name])
      expect(tag.reload.staff_topic_count).to eq(0)
      expect(TopicUser.get(topic, admin).notification_level).to eq(
        TopicUser.notification_levels[:tracking],
      )

      PostCreator.create!(user, topic_id: topic.id, raw: "I have a follow-up question")
      expect(topic.tags.reload).to contain_exactly(other_tag)
      expect(TopicQuery.new(admin).list_unread.topics).to include(topic)
      get "/t/#{topic.id}.json"
      expect(response.parsed_body["unhandled_tagger_resolved"]).to eq(true)

      set_state("handled")
      expect(response.parsed_body["resolved"]).to eq(false)
      expect(topic.tags.reload).to contain_exactly(other_tag)
      PostCreator.create!(user, topic_id: topic.id, raw: "Here is another follow-up question")
      expect(topic.tags.reload).to contain_exactly(tag, other_tag)
      expect(TopicUser.get(topic, admin).notification_level).to eq(
        TopicUser.notification_levels[:tracking],
      )
    end

    it "lets staff reopen a resolved topic immediately" do
      set_state("resolved")
      set_state("unhandled")
      expect(response.parsed_body["resolved"]).to eq(false)
      expect(topic.tags.reload).to contain_exactly(tag, other_tag)
      expect(topic.reload.custom_fields).not_to have_key(DiscourseUnhandledTagger::RESOLVED_FIELD)
    end

    it "clears the resolution when staff manually add the tag" do
      set_state("resolved")
      PostRevisor.new(topic.reload.first_post, topic).revise!(
        admin,
        { tags: [tag.name, other_tag.name] },
        validate_post: false,
      )
      expect(topic.reload.custom_fields).not_to have_key(DiscourseUnhandledTagger::RESOLVED_FIELD)
    end

    it "preserves Watching and only raises the notification level of the staff member who resolves" do
      moderator = Fabricate(:moderator)
      TopicUser.change(
        admin.id,
        topic.id,
        notification_level: TopicUser.notification_levels[:watching],
      )
      TopicUser.change(
        moderator.id,
        topic.id,
        notification_level: TopicUser.notification_levels[:muted],
      )

      set_state("resolved")
      expect(TopicUser.get(topic, admin).notification_level).to eq(
        TopicUser.notification_levels[:watching],
      )
      expect(TopicUser.get(topic, moderator).notification_level).to eq(
        TopicUser.notification_levels[:muted],
      )

      sign_in(moderator)
      set_state("resolved")
      expect(TopicUser.get(topic, moderator).notification_level).to eq(
        TopicUser.notification_levels[:tracking],
      )
    end

    it "keeps the resolution private and rejects changes from non-staff" do
      set_state("resolved")
      sign_in(user)
      get "/t/#{topic.id}.json"
      expect(response.status).to eq(200)
      expect(response.parsed_body).not_to have_key("unhandled_tagger_resolved")
      set_state("unhandled")
      expect(response.status).to eq(403)
      expect(topic.tags.reload).to contain_exactly(other_tag)
    end

    it "keeps the queue tag private with a staff-only tag group" do
      Fabricate(:tag_group, permissions: { "staff" => 1 }, tag_names: [tag.name])
      sign_in(user)
      get "/t/#{topic.id}.json"
      expect(response.parsed_body["tags"].pluck("name")).to contain_exactly(other_tag.name)
      expect(response.parsed_body).not_to have_key("unhandled_tagger_resolved")
    end

    it "rejects private messages and invalid states" do
      set_state("resolved", Fabricate(:private_message_topic))
      expect(response.status).to eq(404)
      set_state("solved")
      expect(response.status).to eq(400)
      expect(topic.tags.reload).to contain_exactly(tag, other_tag)
    end

    it "restores normal reply behavior when disabled" do
      set_state("resolved")
      SiteSetting.unhandled_tagger_resolved_enabled = false
      set_state("handled")
      expect(response.status).to eq(404)
      PostCreator.create!(user, topic_id: topic.id, raw: "Another question for you")
      expect(topic.tags.reload).to contain_exactly(tag, other_tag)
      SiteSetting.unhandled_tagger_resolved_enabled = true
      get "/t/#{topic.id}.json"
      expect(response.parsed_body["unhandled_tagger_resolved"]).to eq(false)
    end
  end
end

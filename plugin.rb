# frozen_string_literal: true

# name: discourse-unhandled-tagger
# about: Add an "unhandled" tag to every topic where non-staff post
# version: 0.1
# authors: Sam Saffron

module ::DiscourseUnhandledTagger
  PLUGIN_NAME = "discourse-unhandled-tagger"
  RESOLVED_FIELD = "unhandled_tagger_resolved"

  def self.resolved_enabled?
    SiteSetting.unhandled_tagger_resolved_enabled && SiteSetting.tagging_enabled &&
      SiteSetting.unhandled_tag.present?
  end
end

require_relative "lib/discourse_unhandled_tagger/engine"

register_asset "stylesheets/unhandled-tagger.scss"
register_svg_icon "shield"

after_initialize do
  register_topic_custom_field_type(DiscourseUnhandledTagger::RESOLVED_FIELD, :boolean)

  add_to_serializer(
    :topic_view,
    :unhandled_tagger_resolved,
    include_condition: -> do
      DiscourseUnhandledTagger.resolved_enabled? && scope.is_staff? &&
        !object.topic.private_message?
    end,
  ) { !!object.topic.custom_fields[DiscourseUnhandledTagger::RESOLVED_FIELD] }

  on(:post_created) do |post, _, user|
    next if SiteSetting.unhandled_tag.blank?
    next if user.staff?
    next if post.topic.private_message?

    DiscourseUnhandledTagger::TopicState.new(post.topic).handle_post(post)
  end

  # Staff can also reopen a topic from the standard tag editor.
  on(:topic_tags_changed) do |topic, changes|
    next unless changes[:user]&.staff?
    next if changes[:new_tag_names].exclude?(SiteSetting.unhandled_tag)
    next if changes[:old_tag_names].include?(SiteSetting.unhandled_tag)

    DiscourseUnhandledTagger::TopicState.new(topic).clear_resolution
  end

  on(:post_edited) do |post, _, revisor|
    next if SiteSetting.unhandled_tag.blank?
    next if post.topic.private_message?
    next unless SiteSetting.verbose_discourse_unhandled_tagger_logging
    next unless revisor.topic_tags_changed?

    if revisor.topic_diff["tags"][0].exclude?(SiteSetting.unhandled_tag) &&
         revisor.topic_diff["tags"][1].include?(SiteSetting.unhandled_tag)
      Rails.logger.warn(
        "Verbose Unhandled Tagger Log: tag added to topic: #{post.topic_id}, post: #{post.id} by #{revisor.guardian.user.username}",
      )
    end

    if revisor.topic_diff["tags"][1].exclude?(SiteSetting.unhandled_tag) &&
         revisor.topic_diff["tags"][0].include?(SiteSetting.unhandled_tag)
      Rails.logger.warn(
        "Verbose Unhandled Tagger Log: tag removed from topic: #{post.topic_id}, post: #{post.id} by #{revisor.guardian.user.username}",
      )
    end
  end
end

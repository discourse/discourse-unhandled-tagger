# frozen_string_literal: true

module DiscourseUnhandledTagger
  class TopicState
    def initialize(topic)
      @topic = topic
    end

    def set!(state, user)
      @topic.with_lock do
        if state == "unhandled"
          add_unhandled_tag
        else
          @topic.topic_tags.joins(:tag).find_by(tags: { name: SiteSetting.unhandled_tag })&.destroy!
        end

        if state == "resolved"
          @topic.custom_fields[RESOLVED_FIELD] = true
          @topic.save_custom_fields
          track_for(user)
        else
          clear_resolution
        end
      end
    end

    def handle_post(post)
      if DiscourseUnhandledTagger.resolved_enabled?
        # Serialize the reply check with staff changes so a concurrent reply can't reopen a resolution.
        @topic.with_lock { add_unhandled_tag(post) unless @topic.custom_fields[RESOLVED_FIELD] }
      elsif add_unhandled_tag(post)
        clear_resolution
      end
    end

    def clear_resolution
      @topic.save_custom_fields if @topic.custom_fields.delete(RESOLVED_FIELD)
    end

    private

    def add_unhandled_tag(post = nil)
      tag = Tag.find_or_create_by!(name: SiteSetting.unhandled_tag)
      return if @topic.tags.exists?(id: tag.id)

      @topic.tags << tag
      if post && SiteSetting.verbose_discourse_unhandled_tagger_logging
        Rails.logger.warn(
          "Verbose Unhandled Tagger Log: tag added to topic: #{@topic.id}, post: #{post.id} by plugin",
        )
      end
      true
    end

    def track_for(user)
      tracking = TopicUser.notification_levels[:tracking]
      level = TopicUser.lock.find_by(topic: @topic, user: user)&.notification_level
      return if level && level >= tracking

      TopicUser.change(
        user.id,
        @topic.id,
        notification_level: tracking,
        notifications_reason_id: TopicUser.notification_reasons[:plugin_changed],
      )
    end
  end
end

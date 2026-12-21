# frozen_string_literal: true

class DiscourseUnhandledTagger::TopicStateController < ::ApplicationController
  requires_plugin DiscourseUnhandledTagger::PLUGIN_NAME
  requires_login

  def update
    raise Discourse::NotFound unless DiscourseUnhandledTagger.resolved_enabled?
    raise Discourse::InvalidAccess unless guardian.is_staff?

    topic = Topic.find(params[:topic_id])
    raise Discourse::NotFound if topic.private_message?
    guardian.ensure_can_see!(topic)

    state = params.require(:state)
    raise Discourse::InvalidParameters.new(:state) if %w[unhandled handled resolved].exclude?(state)

    DiscourseUnhandledTagger::TopicState.new(topic).set!(state, current_user)
    render json: {
             tags: TopicViewSerializer.new(topic, scope: guardian).tags,
             resolved: state == "resolved",
           }
  end
end

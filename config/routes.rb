# frozen_string_literal: true

DiscourseUnhandledTagger::Engine.routes.draw { put "/:topic_id" => "topic_state#update" }

Discourse::Application.routes.draw do
  mount DiscourseUnhandledTagger::Engine, at: "/unhandled-tagger"
end

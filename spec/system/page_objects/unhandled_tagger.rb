# frozen_string_literal: true

module PageObjects
  module Pages
    class UnhandledTagger < PageObjects::Pages::Base
      def handle
        page.find(".topic-footer-main-buttons .handle").click
      end

      def unhandle
        page.find(".topic-footer-main-buttons .unhandle").click
      end

      def handled?
        page.has_css?(".topic-footer-main-buttons .unhandle")
        page.find(".discourse-tags").has_no_content?("unhandled")
      end

      def unhandled?
        page.has_css?(".topic-footer-main-buttons .handle")
        page.find(".discourse-tags").has_content?("unhandled")
      end

      def choose_state(state)
        page.find(".unhandled-tagger-trigger").click
        page.find(".unhandled-tagger__menu [data-state='#{state}']").click
      end

      def has_state?(state)
        page.has_css?(
          ".unhandled-tagger-trigger[data-state='#{state}']",
          text: I18n.t("js.unhandled_tagger.states.#{state}.title"),
        ) { |button| button[:title] == I18n.t("js.unhandled_tagger.states.#{state}.help") }
      end

      def disabled?
        page.has_no_css?(
          ".topic-footer-main-buttons :is(.handle, .unhandle, .unhandled-tagger-trigger)",
        )
      end
    end
  end
end

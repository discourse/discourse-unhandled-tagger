import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { fn } from "@ember/helper";
import { action } from "@ember/object";
import { service } from "@ember/service";
import DMenu from "discourse/float-kit/components/d-menu";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import {
  addUniqueValueToArray,
  removeValueFromArray,
} from "discourse/lib/array-tools";
import Topic from "discourse/models/topic";
import { eq } from "discourse/truth-helpers";
import DButton from "discourse/ui-kit/d-button";
import DDropdownMenu from "discourse/ui-kit/d-dropdown-menu";
import dIcon from "discourse/ui-kit/helpers/d-icon";
import { i18n } from "discourse-i18n";

const [UNHANDLED, HANDLED, RESOLVED] = [
  { id: "unhandled", icon: "circle-exclamation" },
  { id: "handled", icon: "circle-check" },
  { id: "resolved", icon: "shield" },
].map(({ id, icon }) => ({
  id,
  icon,
  title: `unhandled_tagger.states.${id}.title`,
  help: `unhandled_tagger.states.${id}.help`,
}));

export default class HandledButton extends Component {
  static shouldRender({ topic }, { siteSettings, currentUser }) {
    return (
      currentUser?.staff &&
      !topic.isPrivateMessage &&
      siteSettings.tagging_enabled &&
      siteSettings.unhandled_tag
    );
  }

  @service appEvents;
  @service siteSettings;

  @tracked saving = false;

  states = [UNHANDLED, HANDLED, RESOLVED];

  get topic() {
    return this.args.outletArgs.topic;
  }

  get handled() {
    const unhandledTag = this.siteSettings.unhandled_tag;
    return !this.topic
      .get("tags")
      ?.some?.(
        (tag) => (typeof tag === "string" ? tag : tag.name) === unhandledTag
      );
  }

  get currentState() {
    if (!this.handled) {
      return UNHANDLED;
    }
    return this.topic.get("unhandled_tagger_resolved") ? RESOLVED : HANDLED;
  }

  @action
  async setState(state, menu) {
    const topic = this.topic;
    await menu.close({ focusTrigger: true });
    this.saving = true;
    try {
      const { tags, resolved } = await ajax(`/unhandled-tagger/${topic.id}`, {
        type: "PUT",
        data: { state },
      });
      topic.setProperties({ tags, unhandled_tagger_resolved: resolved });
      this.appEvents.trigger("header:show-topic", topic);
    } catch (e) {
      popupAjaxError(e);
    } finally {
      this.saving = false;
    }
  }

  @action
  async setUnhandled(value) {
    const tags = this.topic.tags;
    const unhandledTag = this.siteSettings.unhandled_tag;

    const existingTag = tags.find(
      (tag) => (typeof tag === "string" ? tag : tag.name) === unhandledTag
    );
    if (existingTag !== undefined) {
      removeValueFromArray(tags, existingTag);
    }

    if (value) {
      if (tags.length > 0 && typeof tags[0] !== "string") {
        addUniqueValueToArray(tags, { name: unhandledTag });
      } else {
        addUniqueValueToArray(tags, unhandledTag);
      }
    }

    try {
      await Topic.update(this.topic, { tags });
      this.appEvents.trigger("header:show-topic", this.topic);
    } catch (e) {
      popupAjaxError(e);
    }
  }

  <template>
    {{#if this.siteSettings.unhandled_tagger_resolved_enabled}}
      <DMenu
        data-state={{this.currentState.id}}
        @disabled={{this.saving}}
        @icon={{this.currentState.icon}}
        @identifier="unhandled-tagger"
        @label={{i18n this.currentState.title}}
        @modalForMobile={{true}}
        @title={{i18n this.currentState.help}}
        @triggerClass="btn-default"
      >
        <:trigger>
          {{dIcon "angle-down"}}
        </:trigger>
        <:content as |menu|>
          <DDropdownMenu class="unhandled-tagger__menu" as |dropdown|>
            {{#each this.states as |state|}}
              <dropdown.item>
                <DButton
                  class="notifications-tracking-btn
                    {{if (eq this.currentState.id state.id) '-selected'}}"
                  data-state={{state.id}}
                  @action={{fn this.setState state.id menu}}
                  @ariaPressed={{eq this.currentState.id state.id}}
                >
                  <span class="notifications-tracking-btn__icons">{{dIcon
                      state.icon
                    }}</span>
                  <span class="notifications-tracking-btn__texts">
                    <span class="notifications-tracking-btn__label">{{i18n
                        state.title
                      }}</span>
                    <span class="notifications-tracking-btn__description">{{i18n
                        state.help
                      }}</span>
                  </span>
                </DButton>
              </dropdown.item>
            {{/each}}
          </DDropdownMenu>
        </:content>
      </DMenu>
    {{else if this.handled}}
      <DButton
        class="unhandle"
        @icon="circle-xmark"
        @action={{fn this.setUnhandled true}}
        @label="unhandled_tagger.unhandle.title"
        @title="unhandled_tagger.unhandle.help"
      />
    {{else}}
      <DButton
        class="handle"
        @icon="circle-check"
        @action={{fn this.setUnhandled false}}
        @label="unhandled_tagger.handled.title"
        @title="unhandled_tagger.handled.help"
      />
    {{/if}}
  </template>
}

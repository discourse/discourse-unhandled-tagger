## discourse-unhandled-tagger

The plugin adds the `unhandled` tag when a non-staff member starts a topic or replies. Staff can remove or restore the tag from the topic footer. Private messages are excluded.

### Optional Resolved state

Enable tagging and restrict the configured `unhandled` tag to a tag group that only staff can see and use. The footer and resolution field are staff-only. Discourse tag group permissions control access to the tag itself.

Enable `unhandled_tagger_resolved_enabled` to replace the one-click button with a state menu.

| State | In the unhandled queue | After a non-staff reply |
| --- | --- | --- |
| Unhandled | Yes | Unhandled |
| Handled | No | Unhandled |
| Resolved | No | Resolved |

Resolving a topic removes the tag and sets a topic custom field. Only the person choosing Resolved moves to Tracking. Watching stays unchanged. Reopening a topic leaves notification levels alone. Adding the tag manually also reopens the topic. Accepting a solution is independent of this menu.

Turning the setting off restores the original button and reply behavior. Existing resolutions are ignored while disabled. A new non-staff post clears the previous resolution when it puts the topic back in the queue.

Customize the wording under **Admin → Appearance → Site texts** by searching for `unhandled_tagger.states`.

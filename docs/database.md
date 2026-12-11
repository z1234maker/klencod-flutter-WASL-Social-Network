# Database
| Migration | Tables |
|---|---|
| 0001 | extensions, `set_updated_at` |
| 0002 | profiles, user_settings, follows, blocks, mutes, admin_roles + helpers |
| 0003 | posts, post_media, hashtags, post_hashtags, likes, comments, saves |
| 0004 | reports, moderation_actions, admin_audit_logs |

PENDING (later phases): user_devices, linked_accounts, shares, stories, story_views,
reels, reel_views, audio_tracks, conversations, conversation_members, messages,
message_attachments, notifications, notification_preferences, live_streams,
live_participants, admin_permissions, moderation_queue, translations, supported_languages.
Denormalized counters (likes/comments/followers) and feed pagination RPCs: Phase 4.

Apply: `supabase db reset` (local) or `supabase db push` (linked project).
Smoke test: `backend/supabase/tests_rls.sql`.

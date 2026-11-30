# The Gavel

The Gavel schedules, The Arena hosts. People post a debate for a set time,
others take its seats (debaters, a moderator, judges), and at the start time
an Arena room opens with everyone already in their seats.

- **Flutter** (iOS + Android), app id `live.thegavel.gavel`.
- **Supabase**: The Arena's own project (`../arena-dtd/supabase`). Accounts,
  ages, blocks and the moderator / judge sign-up (`community_roles`, with its
  records and stars) are shared, so a reputation carries across both apps.
  Everything of The Gavel's is named `gavel_*` and lives in that repo's
  migrations (`20261129010000_the_gavel.sql`) with its tests
  (`supabase/tests/gavel_test.sql`). Rules live in the database, not here.
- **LiveKit Cloud** (The Arena's): each channel is a push-to-talk call named
  `gavel-<channel id>`. The `gavel-token` edge function decides who gets a
  microphone from `gavel_voice_for`. Nothing said is recorded; a channel
  keeps only who spoke, when and for how long (`gavel_chirps`).

## How it works

1. **New debate** posts to the **Board** (`gavel_create_debate`): motion,
   format (The Arena's styles), time, team size, the host's side, whether it
   wants a moderator, 1 to 3 judges. Hosting 3v3 and up needs the full Arena
   Pass, as in The Arena.
2. Each debate has a **channel**. Its host and seat holders can talk there;
   everyone else listens. Tap an empty seat to take it (`gavel_take_seat`).
3. **People** lists moderators and judges. A host can invite one
   (`gavel_invite`); two adults can open a one-to-one channel
   (`gavel_open_direct`, never with a member under 18).
4. A job runs every minute (`private.gavel_tick`): a reminder 15 minutes
   ahead, and at the start time `private.gavel_open` creates the Arena room,
   seats everyone and sends the push. The host or moderator can open it up to
   15 minutes early (`gavel_open_room`).

## Design

From the Claude Design project "Debate Forum Paper": warm paper ground,
Libre Caslon headings, Source Serif body, IBM Plex Mono labels and buttons,
purple accent with scarlet marks, outlined buttons (never filled), Phosphor
icons. Tokens are in `lib/theme.dart`; shared pieces in `lib/widgets/paper.dart`.

## Rules for working here

- Small files, one job each. `dart format --line-length 120`, `flutter analyze` clean.
- A new rule about who may do what goes in the database with a test in
  `../arena-dtd/supabase/tests/`.
- Icon-only buttons get a tooltip or a Semantics label.
- No secrets in the repo. The Supabase publishable key is meant to ship.
- Names and photos are changed in The Arena (its photo check runs there).

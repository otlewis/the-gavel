/// The Gavel shares The Arena's Supabase project: one account for both apps.
/// The publishable key is meant to ship in apps; the database's own rules
/// protect the data.
const supabaseUrl = 'https://xjfkquyobiklrvgqwhgr.supabase.co';
const supabasePublishableKey = 'sb_publishable_afix3eXNOmZeWVdfMO3Xrw_6lQITrzq';

/// Where a debate is held once its room opens.
const arenaAppStoreUrl = 'https://apps.apple.com/app/the-arena-dtd/id6749600686';
const arenaPlayStoreUrl = 'https://play.google.com/store/apps/details?id=com.thearenadtd.app';

const termsUrl = 'https://thearenadtd.com/terms.html';
const privacyUrl = 'https://thearenadtd.com/privacy.html';

/// Sign in with Google: OAuth clients in the the-arena-dtd Google Cloud
/// project (shared with The Arena). Supabase checks ID tokens against the web
/// client; the iOS client is The Gavel's own.
const googleWebClientId = '1060152155160-bi7bph644ebadmnch927ti5hmpram8so.apps.googleusercontent.com';
const googleIosClientId = '1060152155160-sv7kmpi24ted1s0d09nbtpb56ef0qdb0.apps.googleusercontent.com';

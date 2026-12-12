/// Build-time switch for the fictional offline sample catalog
/// (`lib/data/mock_data.dart`).
///
/// Off by default: production builds never show invented stories, prices or
/// weather. When the backend is unreachable they show an honest offline state
/// instead. Turn it on for local demos / UI work with:
///
/// ```sh
/// webdev serve -- '--define=build_web_compilers:ddc=environment={"READMORE_SAMPLE_DATA":"true"}'
/// ```
///
/// (or `-DREADMORE_SAMPLE_DATA=true` for dart2js builds). Tests can opt in per
/// instance via `ApiNewsService(useSampleData: true)` or by using
/// `MockNewsService` directly.
const bool kUseSampleData = bool.fromEnvironment('READMORE_SAMPLE_DATA', defaultValue: false);

/// Label shown wherever sample content is on screen.
const String kSampleContentLabel = 'Sample content — not real news';

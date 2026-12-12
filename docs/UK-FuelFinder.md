# UK Fuel Finder (experimental)

Register for individual information-recipient credentials through https://www.gov.uk/guidance/access-the-latest-fuel-prices-and-forecourt-data-via-api-or-email . Select UK - Fuel Finder in the search provider menu and enter your own Client ID and Client Secret. The secret and access token are held in memory only; re-enter the secret after restarting. The client ID and search preferences are stored using the application's existing settings mechanism. Never share credentials or include them in a bug report.

This provider calls the government service directly over HTTPS. It downloads station and price batches sequentially, with pacing and retry handling, and retains the completed dataset in memory for 15 minutes before refreshing on search. Initial download may take several minutes. A UK internet connection may be necessary. GPS and the existing address lookup are supported. No credentials are sent to the address lookup service.

For compatibility with the existing shared list and cover, prices are shown in pounds per litre (e.g. 1.459 = 145.9p/l) and distances in kilometres. Station details show pence per litre. Suspiciously low, missing or invalid prices are excluded rather than corrected speculatively.

Source: UK Government Fuel Finder; Crown copyright, Open Government Licence v3.0. See the government service terms before reusing the data.

## Validation before upstream submission

- Build with the existing Sailfish SDK workflow; verify FuelFinder.qml and FuelFinderApi.js are installed in the RPM.
- Check provider selection and restoration after restarting, credential masking, and invalid credential handling.
- Test valid authentication, pagination termination, timeout, 429 and 5xx handling on a UK connection.
- Compare local station names, prices and distances with the official data; test all six grades, GPS, address search, details, favourites and active cover.
- Confirm that the existing providers behave as before.
- No live API or device test has yet been performed. Opening hours, persistent offline cache, miles and shared-list pence formatting are not included in this initial implementation.

API references: official GOV.UK guidance above; public developer portal https://www.developer.fuel-finder.service.gov.uk/public-api ; independently documented operational behaviour https://fuelhunter.co.uk/developers .

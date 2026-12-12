# UK Fuel Finder (experimental)

Register for individual information-recipient credentials through https://www.gov.uk/guidance/access-the-latest-fuel-prices-and-forecourt-data-via-api-or-email . Select UK - Fuel Finder in the search provider menu and enter your own Client ID and Client Secret. Select Save credentials securely to store the secret using Sailfish Secrets (device-lock protected, owner-only). The access token stays in memory. Forget saved secret removes the stored credential. If secure storage is unavailable, the secret stays in memory only. The client ID and search preferences are stored using the application's existing settings mechanism. Never share credentials or include them in a bug report.

This provider calls the government service directly over HTTPS. It downloads station and price batches sequentially, with pacing and retry handling, and retains the last complete dataset in a local SQLite cache across restarts and refreshes after 15 minutes on search. If refresh fails, results are labelled Cached and station details show the dataset retrieval time. Initial download may take several minutes. A UK internet connection may be necessary. GPS, dedicated full UK postcode lookup via Postcodes.io, and the existing address lookup are supported. Up to 50 postcode coordinates are cached on the device; no Fuel Finder credentials are sent to Postcodes.io. No credentials are sent to the address lookup service.

For compatibility with the existing shared list and cover, prices are shown in pounds per litre (e.g. 1.459 = 145.9p/l) and distances in kilometres. Station details show pence per litre. Suspiciously low, missing or invalid prices are excluded rather than corrected speculatively.

Source: UK Government Fuel Finder; Crown copyright, Open Government Licence v3.0. See the government service terms before reusing the data.

## Validation before upstream submission

- Build with the existing Sailfish SDK workflow; verify FuelFinder.qml and FuelFinderApi.js are installed in the RPM.
- Check provider selection and restoration after restarting, credential masking, and invalid credential handling.
- Test valid authentication, pagination termination, timeout, 429 and 5xx handling on a UK connection.
- Compare local station names, prices and distances with the official data; test all six grades, GPS, address search, details, favourites and active cover.
- Confirm that the existing providers behave as before.
- Alpha 1 passed live API and device tests. Alpha 2 secure storage, offline cache and postcode lookup require device validation. Opening hours, miles and shared-list pence formatting remain outside this change. Run sfdk check -s harbour on the rebuilt RPM; existing upstream Privileged permission may be reported and is not removed here pending maintainer review.

API references: official GOV.UK guidance above; public developer portal https://www.developer.fuel-finder.service.gov.uk/public-api ; independently documented operational behaviour https://fuelhunter.co.uk/developers .

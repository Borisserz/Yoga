# Yoga Remote Config keys

Shared Firebase project: `serzhanovich-ecosystem-ce700`.

Use **yoga-prefixed** keys so Food/Workout RC values are not applied to Yoga.

| Key | Type | Purpose | Example |
|-----|------|---------|---------|
| `yoga_minimum_ios_version` | String | Hard / blocking update | `1.0` |
| `yoga_recommended_ios_version` | String | Soft update alert | `1.0` |
| `yoga_app_store_url` | String | App Store product page | `https://apps.apple.com/app/id6795662863` |
| `yoga_ai_enabled` | Boolean | Enable/disable Cloud AI opt-in | `false` (`true` once `yogaAiProxy` is live) |
| `yoga_ai_proxy_url` | String | HTTPS Cloud Function URL | `https://us-central1-serzhanovich-ecosystem-ce700.cloudfunctions.net/yogaAiProxy` |

Empty strings = no gate. Debug/simulator always bypasses hard/soft gates.

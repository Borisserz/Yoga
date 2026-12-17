# Archive → App Store Connect

## Already configured in the project
- Shared scheme `Yoga1` → **Archive = Release**
- Deployment target **iOS 18.6** (app + tests)
- Display Name **Yoga Coach & relax**
- Category **Healthcare & Fitness**
- Team `LSCCP92LMG`, bundle `com.borisdev.Yoga`

## From Xcode (usual path)
1. Select scheme **Yoga1**, destination **Any iOS Device**
2. **Product → Archive**
3. Organizer → **Distribute App** → App Store Connect → Upload

## Optional CLI after Archive
```bash
# Replace ARCHIVE_PATH with the .xcarchive from Organizer
xcodebuild -exportArchive \
  -archivePath ARCHIVE_PATH \
  -exportOptionsPlist ExportOptions-AppStore.plist \
  -exportPath /tmp/Yoga1Export
```

`ExportOptions-AppStore.plist` uses method `app-store-connect`, team `LSCCP92LMG`, symbols upload on.

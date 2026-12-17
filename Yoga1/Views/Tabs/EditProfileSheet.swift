internal import SwiftUI
import PhotosUI

struct AvatarPreset: Identifiable, Hashable {
    let id: Int
    let iconName: String
    let gradient: [Color]
}

let avatarPresets = [
    AvatarPreset(id: 0, iconName: "figure.yoga", gradient: [.mint, .teal]),
    AvatarPreset(id: 1, iconName: "sparkles", gradient: [.orange, .pink]),
    AvatarPreset(id: 2, iconName: "leaf.fill", gradient: [.green, .mint]),
    AvatarPreset(id: 3, iconName: "bolt.fill", gradient: [.purple, .blue]),
    AvatarPreset(id: 4, iconName: "heart.fill", gradient: [.red, .pink]),
    AvatarPreset(id: 5, iconName: "moon.stars.fill", gradient: [.indigo, .purple])
]

struct EditProfileSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(ThemeManager.self) private var themeManager
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let app: AppState

    @State private var profileName: String
    @State private var selectedPresetIndex: Int
    @State private var selectedPhotoData: Data?
    @State private var previewImage: UIImage?
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var photoLoadTask: Task<Void, Never>?
    @State private var isLoadingPhoto = false
    @State private var photoLoadErrorKey: String?

    init(app: AppState) {
        self.app = app
        _profileName = State(initialValue: app.displayName)
        _selectedPresetIndex = State(initialValue: app.avatarPresetIndex)
        _selectedPhotoData = State(initialValue: app.avatarData)
        _previewImage = State(initialValue: app.avatarImage)
    }

    var body: some View {
        let palette = themeManager.palette(for: colorScheme)
        let ctaForeground: Color = palette.isDark ? .black : .white

        ZStack {
            SanctuaryBackdropView(animate: false)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 28) {
                    headerSection(palette: palette)
                    avatarPreviewSection(palette: palette, badgeForeground: ctaForeground)
                    if let photoLoadErrorKey {
                        Text(LocalizedStringKey(photoLoadErrorKey))
                            .font(SanctuaryFont.roundedCaption(12))
                            .foregroundStyle(palette.secondaryAccent)
                            .multilineTextAlignment(.center)
                    }
                    presetSelectorSection(palette: palette)
                    nameInputSection(palette: palette)
                    actionButtonsSection(palette: palette, ctaForeground: ctaForeground)
                }
                .padding(.horizontal)
            }
        }
        .onChange(of: selectedPhotoItem) { _, newItem in
            photoLoadTask?.cancel()
            guard let newItem else { return }
            isLoadingPhoto = true
            photoLoadErrorKey = nil
            photoLoadTask = Task {
                guard let rawData = try? await newItem.loadTransferable(type: Data.self),
                      !Task.isCancelled else {
                    await MainActor.run {
                        isLoadingPhoto = false
                        photoLoadErrorKey = "avatar.load_error"
                    }
                    return
                }
                let processed: (data: Data, image: UIImage)? = await Task.detached(priority: .userInitiated) {
                    guard let jpeg = AvatarStorage.downsampleToJPEG(rawData),
                          let image = UIImage(data: jpeg) else {
                        return nil
                    }
                    return (jpeg, image)
                }.value
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    if let processed {
                        selectedPhotoData = processed.data
                        previewImage = processed.image
                        photoLoadErrorKey = nil
                    } else {
                        photoLoadErrorKey = "avatar.load_error"
                    }
                    isLoadingPhoto = false
                }
            }
        }
        .onDisappear {
            photoLoadTask?.cancel()
            photoLoadTask = nil
        }
    }

    private func headerSection(palette: SanctuaryPalette) -> some View {
        HStack {
            Text("Edit Profile")
                .font(SanctuaryFont.serifTitle(24))
                .foregroundStyle(palette.textPrimary)
            Spacer()

            Button {
                HapticsManager.shared.playLightImpact()
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(palette.textSecondary)
                    .padding(10)
                    .sanctuaryGlass(cornerRadius: 20)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(L("Close"))
        }
        .padding(.top, 16)
    }

    private func avatarPreviewSection(palette: SanctuaryPalette, badgeForeground: Color) -> some View {
        let ringColors = selectedPhotoData != nil
            ? [palette.primaryAccent, palette.secondaryAccent]
            : (avatarPresets[safe: selectedPresetIndex]?.gradient ?? [palette.primaryAccent, palette.secondaryAccent])

        return VStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(palette.border, lineWidth: 8)
                    .frame(width: 140, height: 140)

                Circle()
                    .stroke(LinearGradient(colors: ringColors, startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 2)
                    .frame(width: 130, height: 130)
                    .shadow(color: palette.primaryAccent.opacity(0.2), radius: 8)

                avatarCircleContent

                PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                    ZStack {
                        Circle()
                            .fill(palette.primaryAccent)
                            .frame(width: 38, height: 38)
                            .shadow(color: .black.opacity(0.25), radius: 4)
                        Image(systemName: "camera.fill")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(badgeForeground)
                    }
                }
                .buttonStyle(.plain)
                .offset(x: 44, y: 44)
            }

            if selectedPhotoData != nil {
                Button {
                    HapticsManager.shared.playLightImpact()
                    photoLoadTask?.cancel()
                    isLoadingPhoto = false
                    selectedPhotoData = nil
                    previewImage = nil
                    selectedPhotoItem = nil
                } label: {
                    Text("Remove Photo")
                        .font(SanctuaryFont.roundedCaption(11))
                        .foregroundStyle(.red)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.red.opacity(0.14), in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private var avatarCircleContent: some View {
        if isLoadingPhoto {
            Circle()
                .fill(Color.black.opacity(0.25))
                .frame(width: 120, height: 120)
                .overlay(ProgressView())
        } else if let previewImage {
            Image(uiImage: previewImage)
                .resizable()
                .scaledToFill()
                .frame(width: 120, height: 120)
                .clipShape(Circle())
        } else {
            let preset = avatarPresets[safe: selectedPresetIndex] ?? avatarPresets[0]
            ZStack {
                Circle()
                    .fill(LinearGradient(colors: preset.gradient, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 120, height: 120)
                Image(systemName: preset.iconName)
                    .font(.system(size: 48))
                    .foregroundStyle(.white)
            }
        }
    }

    private func presetSelectorSection(palette: SanctuaryPalette) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Choose Avatar Preset")
                .font(SanctuaryFont.roundedTitle(13))
                .foregroundStyle(palette.textSecondary)
                .padding(.horizontal, 4)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 14) {
                    ForEach(avatarPresets) { preset in
                        let isSelected = (selectedPresetIndex == preset.id && selectedPhotoData == nil)

                        Button {
                            HapticsManager.shared.playLightImpact()
                            photoLoadTask?.cancel()
                            isLoadingPhoto = false
                            selectedPhotoData = nil
                            previewImage = nil
                            selectedPhotoItem = nil
                            selectedPresetIndex = preset.id
                        } label: {
                            ZStack {
                                Circle()
                                    .fill(LinearGradient(colors: preset.gradient, startPoint: .topLeading, endPoint: .bottomTrailing))
                                    .frame(width: 54, height: 54)
                                    .overlay(Circle().strokeBorder(isSelected ? palette.textPrimary : Color.clear, lineWidth: 2.5))
                                    .shadow(color: preset.gradient.first?.opacity(isSelected ? 0.45 : 0.0) ?? .clear, radius: 8)

                                Image(systemName: preset.iconName)
                                    .font(.system(size: 22))
                                    .foregroundStyle(.white)

                                if isSelected {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 16))
                                        .foregroundStyle(palette.primaryAccent)
                                        .background(palette.surface, in: Circle())
                                        .offset(x: 18, y: -18)
                                }
                            }
                            .scaleEffect(isSelected ? 1.08 : 1.0)
                            .animation(reduceMotion ? nil : .spring(response: 0.3, dampingFraction: 0.7), value: isSelected)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 8)
                .padding(.horizontal, 4)
            }
        }
    }

    private func nameInputSection(palette: SanctuaryPalette) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Profile Name")
                .font(SanctuaryFont.roundedTitle(13))
                .foregroundStyle(palette.textSecondary)
                .padding(.horizontal, 4)

            HStack {
                Image(systemName: "person.fill")
                    .foregroundStyle(palette.textSecondary)
                    .frame(width: 24)

                TextField("Enter your name", text: $profileName)
                    .font(SanctuaryFont.roundedTitle(15))
                    .foregroundStyle(palette.textPrimary)
                    .textInputAutocapitalization(.words)
                    .submitLabel(.done)
                    .onChange(of: profileName) { _, updated in
                        if updated.count > 32 {
                            profileName = String(updated.prefix(32))
                        }
                    }

                if !profileName.isEmpty {
                    Button {
                        profileName = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(palette.textSecondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .sanctuaryGlass(cornerRadius: 18)
        }
    }

    private func actionButtonsSection(palette: SanctuaryPalette, ctaForeground: Color) -> some View {
        let isEmptyName = profileName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        return VStack(spacing: 12) {
            Button {
                HapticsManager.shared.playSuccess()
                app.updateProfile(
                    name: profileName,
                    avatarData: selectedPhotoData,
                    avatarPresetIndex: selectedPresetIndex,
                    predecodedImage: previewImage
                )
                dismiss()
            } label: {
                Text("Save Changes")
                    .font(SanctuaryFont.roundedTitle(15))
                    .foregroundStyle(ctaForeground)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(palette.primaryAccent, in: Capsule())
                    .shadow(color: palette.primaryAccent.opacity(0.32), radius: 8, y: 3)
            }
            .buttonStyle(.tactile)
            .disabled(isEmptyName || isLoadingPhoto)
            .opacity((isEmptyName || isLoadingPhoto) ? 0.55 : 1.0)

            Button {
                HapticsManager.shared.playLightImpact()
                dismiss()
            } label: {
                Text("Cancel")
                    .font(SanctuaryFont.roundedTitle(15))
                    .foregroundStyle(palette.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .sanctuaryGlass(cornerRadius: 28)
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 16)
        .padding(.bottom, 24)
    }
}

extension Array {
    subscript(safe index: Index) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}

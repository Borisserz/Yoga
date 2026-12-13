internal import SwiftUI

struct AIPoseAnalysisCarousel: View {
    let pose: YogaPose
    let aiData: AIPoseAnalysisData
    let categoryData: AICategoryAnalysisData

    var body: some View {
        TabView {
            techniqueCard
            proTipCard
            benefitsAndRisksCard
            categoryStyleCard
        }
        .frame(height: 165)
        .tabViewStyle(.page(indexDisplayMode: .always))
    }

    private var techniqueCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "figure.yoga")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(pose.gradient.first ?? .mint)
                Text("Technique")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }

            Text(aiData.technique)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.8))
                .lineSpacing(3)
                .lineLimit(5)
            Spacer()
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.white.opacity(0.02))
        .cornerRadius(18)
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .strokeBorder(Color.white.opacity(0.06), lineWidth: 1)
        )
        .padding(.horizontal, 4)
    }

    private var proTipCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "lightbulb.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(.yellow)
                Text("Pro Tip")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }

            Text(aiData.aiTip)
                .font(.system(size: 11, weight: .medium).italic())
                .foregroundStyle(.yellow.opacity(0.85))
                .lineSpacing(3)
                .lineLimit(5)
            Spacer()
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.yellow.opacity(0.02))
        .cornerRadius(18)
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .strokeBorder(Color.yellow.opacity(0.12), lineWidth: 1)
        )
        .padding(.horizontal, 4)
    }

    private var benefitsAndRisksCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "checkmark.shield.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(.mint)
                Text("Benefits & Risks")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }

            HStack(alignment: .top, spacing: 12) {
                // Pros
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(aiData.pros.prefix(2), id: \.self) { item in
                        HStack(alignment: .top, spacing: 4) {
                            Text("•")
                                .foregroundStyle(.mint)
                            Text(item)
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(.white.opacity(0.75))
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                // Cons
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(aiData.cons.prefix(2), id: \.self) { item in
                        HStack(alignment: .top, spacing: 4) {
                            Text("•")
                                .foregroundStyle(.orange)
                            Text(item)
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(.white.opacity(0.75))
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Spacer()
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.white.opacity(0.02))
        .cornerRadius(18)
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .strokeBorder(Color.white.opacity(0.06), lineWidth: 1)
        )
        .padding(.horizontal, 4)
    }

    private var categoryStyleCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "info.circle.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(pose.category.tint)
                Text(L("Style: %@", pose.category.title))
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
            }

            Text(categoryData.description)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.8))
                .lineSpacing(3)
                .lineLimit(5)
            Spacer()
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(pose.category.tint.opacity(0.02))
        .cornerRadius(18)
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .strokeBorder(pose.category.tint.opacity(0.12), lineWidth: 1)
        )
        .padding(.horizontal, 4)
    }
}

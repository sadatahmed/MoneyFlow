//
//  OnboardingView.swift
//  MoneyFlow
//

import SwiftUI

/// First-launch walkthrough. Pages come from `OnboardingViewModel`.
struct OnboardingView: View {
    @StateObject private var viewModel = OnboardingViewModel()

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                if !viewModel.isOnLastPage {
                    Button("Skip") { withAnimation { viewModel.skip() } }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(height: 44)
            .padding(.horizontal, 24)

            TabView(selection: $viewModel.currentPage) {
                ForEach(Array(viewModel.pages.enumerated()), id: \.element.id) { index, page in
                    OnboardingPage(page: page)
                        .tag(index)
                }
                NamePage(name: $viewModel.name, onSubmit: viewModel.complete)
                    .tag(viewModel.pages.count)
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            PageDots(count: viewModel.pageCount, current: viewModel.currentPage)
                .padding(.bottom, 24)

            Button(viewModel.buttonTitle) {
                withAnimation(.snappy) { viewModel.advance() }
            }
            .buttonStyle(PrimaryButtonStyle())
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
        .background(Color.systemGroupedBackground.ignoresSafeArea())
    }
}

struct OnboardingPage: View {
    let page: OnboardingViewModel.Page

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            Image(systemName: page.imageName)
                .font(.system(size: 56, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 148, height: 148)
                .background(RoundedRectangle(cornerRadius: 44, style: .continuous).fill(AppPalette.heroGradient))
                .shadow(color: AppPalette.heroShadow, radius: 24, y: 14)
                .padding(.bottom, 28)

            VStack(spacing: 12) {
                Text(page.title)
                    .font(.system(.title, weight: .bold))
                    .foregroundStyle(AppPalette.ink)
                    .multilineTextAlignment(.center)
                Text(page.description)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 32)
            // One part space above the content, two below.
            Spacer(minLength: 0)
            Spacer(minLength: 0)
        }
    }
}

/// Last page: optional name for the Dashboard greeting.
struct NamePage: View {
    @Binding var name: String
    let onSubmit: () -> Void

    var body: some View {
        // One part space above the content, two below, with 24pt between every piece.
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            VStack(spacing: 24) {
                Image(systemName: "hand.wave.fill")
                    .font(.system(size: 52, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 132, height: 132)
                    .background(RoundedRectangle(cornerRadius: 40, style: .continuous).fill(AppPalette.heroGradient))
                    .shadow(color: AppPalette.heroShadow, radius: 24, y: 14)

                VStack(spacing: 10) {
                    Text("What should we call you?")
                        .font(.system(.title2, weight: .bold))
                        .foregroundStyle(AppPalette.ink)
                    Text("Optional. You can change it in Settings.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                TextField("Your name", text: $name)
                    .font(.title3.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .textContentType(.givenName)
                    .textInputAutocapitalization(.sentences)
                    .submitLabel(.go)
                    .onSubmit(onSubmit)
                    .padding(.vertical, 14)
                    .background(Color.secondarySystemGroupedBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .padding(.horizontal, 32)
            }
            .padding(.vertical, 24)
            Spacer(minLength: 0)
            Spacer(minLength: 0)
        }
    }
}

struct PageDots: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(index == current ? AppPalette.ink : AppPalette.ink.opacity(0.2))
                    .frame(width: index == current ? 22 : 7, height: 7)
            }
        }
        .animation(.snappy, value: current)
        .accessibilityHidden(true)
    }
}

#Preview {
    OnboardingView()
}

internal import SwiftUI

enum YogaLibrary {
    static let originalBundledPoseKeys: Set<String> = [
        "balasana", "bridge", "cat_cow", "cobra", "corpse",
        "downward_dog", "tadasana", "vrksasana", "warrior_i", "warrior_ii",
        "boat", "plank", "seated_forward_bend", "seated_twist", "triangle",
        "utkatasana", "bakasana", "camel", "half_moon", "pigeon"
    ]

    static let wave4MobilityPoseKeys: Set<String> = [
        "thread_the_needle", "puppy_pose", "lizard_lunge", "malasana",
        "happy_baby", "supine_twist", "legs_up_wall", "neck_release",
        "seated_side_stretch", "low_lunge", "sphinx", "standing_forward_fold",
        "butterfly", "side_plank", "warrior_iii", "bow_pose",
        "wide_legged_fold", "eagle_pose"
    ]

    static let poses: [YogaPose] = [
        // MARK: Original 20 Studio Poses
        YogaPose(
            key: "balasana", sanskrit: "Balasana", level: 1, holdSeconds: 60,
            gradient: [.indigo, .cyan], category: .restorative,
            focusZones: [.back, .hips, .calm], arcPhase: .cooldown
        ),
        YogaPose(
            key: "bridge", sanskrit: "Setu Bandhasana", level: 1, holdSeconds: 30,
            gradient: [.indigo, .purple], category: .strength,
            focusZones: [.back, .core, .hips], arcPhase: .main
        ),
        YogaPose(
            key: "cat_cow", sanskrit: "Marjaryasana-Bitilasana", level: 1, holdSeconds: 30,
            gradient: [.mint, .green], category: .flexibility,
            focusZones: [.back, .neck, .shoulders], arcPhase: .warmup
        ),
        YogaPose(
            key: "cobra", sanskrit: "Bhujangasana", level: 1, holdSeconds: 20,
            gradient: [.red, .orange], category: .flexibility,
            focusZones: [.back, .shoulders], arcPhase: .warmup
        ),
        YogaPose(
            key: "corpse", sanskrit: "Savasana", level: 1, holdSeconds: 90,
            gradient: [.indigo, .cyan], category: .restorative,
            focusZones: [.calm], arcPhase: .cooldown
        ),
        YogaPose(
            key: "downward_dog", sanskrit: "Adho Mukha Svanasana", level: 1, holdSeconds: 40,
            gradient: [.blue, .mint], category: .flexibility,
            focusZones: [.hamstrings, .shoulders, .back], arcPhase: .warmup
        ),
        YogaPose(
            key: "tadasana", sanskrit: "Tadasana", level: 1, holdSeconds: 30,
            gradient: [.orange, .pink], category: .balance,
            focusZones: [.core, .calm], arcPhase: .warmup
        ),
        YogaPose(
            key: "vrksasana", sanskrit: "Vrksasana", level: 1, holdSeconds: 30,
            gradient: [.green, .yellow], category: .balance,
            focusZones: [.hips, .core, .calm], arcPhase: .main
        ),
        YogaPose(
            key: "warrior_i", sanskrit: "Virabhadrasana I", level: 1, holdSeconds: 25,
            gradient: [.teal, .blue], category: .strength,
            focusZones: [.hips, .shoulders, .core], arcPhase: .main
        ),
        YogaPose(
            key: "warrior_ii", sanskrit: "Virabhadrasana II", level: 1, holdSeconds: 20,
            gradient: [.mint, .teal], category: .strength,
            focusZones: [.hips, .shoulders, .core], arcPhase: .main
        ),
        YogaPose(
            key: "boat", sanskrit: "Navasana", level: 2, holdSeconds: 20,
            gradient: [.orange, .yellow], category: .strength,
            focusZones: [.core, .hips], arcPhase: .peak
        ),
        YogaPose(
            key: "plank", sanskrit: "Phalakasana", level: 2, holdSeconds: 30,
            gradient: [.orange, .red], category: .strength,
            focusZones: [.core, .shoulders], arcPhase: .main
        ),
        YogaPose(
            key: "seated_forward_bend", sanskrit: "Paschimottanasana", level: 2, holdSeconds: 40,
            gradient: [.cyan, .blue], category: .flexibility,
            focusZones: [.hamstrings, .back, .calm], arcPhase: .cooldown
        ),
        YogaPose(
            key: "seated_twist", sanskrit: "Ardha Matsyendrasana", level: 2, holdSeconds: 30,
            gradient: [.green, .teal], category: .flexibility,
            focusZones: [.back, .hips], arcPhase: .cooldown
        ),
        YogaPose(
            key: "triangle", sanskrit: "Trikonasana", level: 2, holdSeconds: 30,
            gradient: [.pink, .orange], category: .flexibility,
            focusZones: [.hamstrings, .hips, .back], arcPhase: .main
        ),
        YogaPose(
            key: "utkatasana", sanskrit: "Utkatasana", level: 2, holdSeconds: 25,
            gradient: [.red, .purple], category: .strength,
            focusZones: [.core, .hips, .shoulders], arcPhase: .peak
        ),
        YogaPose(
            key: "bakasana", sanskrit: "Bakasana", level: 3, holdSeconds: 15,
            gradient: [.purple, .blue], category: .balance,
            focusZones: [.core, .shoulders], arcPhase: .peak
        ),
        YogaPose(
            key: "camel", sanskrit: "Ustrasana", level: 3, holdSeconds: 25,
            gradient: [.red, .purple], category: .flexibility,
            focusZones: [.back, .shoulders, .hips], arcPhase: .peak
        ),
        YogaPose(
            key: "half_moon", sanskrit: "Ardha Chandrasana", level: 3, holdSeconds: 20,
            gradient: [.yellow, .orange], category: .balance,
            focusZones: [.hips, .hamstrings, .core], arcPhase: .peak
        ),
        YogaPose(
            key: "pigeon", sanskrit: "Eka Pada Rajakapotasana", level: 3, holdSeconds: 40,
            gradient: [.purple, .pink], category: .flexibility,
            focusZones: [.hips, .back, .calm], arcPhase: .cooldown
        ),

        // MARK: Wave 4 Mobility, Office & Restorative Poses
        YogaPose(
            key: "thread_the_needle", sanskrit: "Parsva Balasana", level: 1, holdSeconds: 30,
            gradient: [.indigo, .mint], category: .restorative,
            focusZones: [.shoulders, .back, .neck], arcPhase: .warmup
        ),
        YogaPose(
            key: "puppy_pose", sanskrit: "Uttana Shishosana", level: 1, holdSeconds: 40,
            gradient: [.mint, .cyan], category: .flexibility,
            focusZones: [.shoulders, .back], arcPhase: .warmup
        ),
        YogaPose(
            key: "lizard_lunge", sanskrit: "Utthan Pristhasana", level: 2, holdSeconds: 35,
            gradient: [.orange, .teal], category: .flexibility,
            focusZones: [.hips, .hamstrings], arcPhase: .main
        ),
        YogaPose(
            key: "malasana", sanskrit: "Malasana", level: 1, holdSeconds: 35,
            gradient: [.teal, .green], category: .balance,
            focusZones: [.hips, .back], arcPhase: .main
        ),
        YogaPose(
            key: "happy_baby", sanskrit: "Ananda Balasana", level: 1, holdSeconds: 45,
            gradient: [.cyan, .indigo], category: .restorative,
            focusZones: [.hips, .back, .calm], arcPhase: .cooldown
        ),
        YogaPose(
            key: "supine_twist", sanskrit: "Supta Matsyendrasana", level: 1, holdSeconds: 40,
            gradient: [.purple, .indigo], category: .restorative,
            focusZones: [.back, .hips, .calm], arcPhase: .cooldown
        ),
        YogaPose(
            key: "legs_up_wall", sanskrit: "Viparita Karani", level: 1, holdSeconds: 60,
            gradient: [.indigo, .blue], category: .restorative,
            focusZones: [.calm, .hamstrings], arcPhase: .cooldown
        ),
        YogaPose(
            key: "neck_release", sanskrit: "Kantha Sanchalana", level: 1, holdSeconds: 30,
            gradient: [.mint, .indigo], category: .restorative,
            focusZones: [.neck, .shoulders, .calm], arcPhase: .warmup
        ),
        YogaPose(
            key: "seated_side_stretch", sanskrit: "Parsva Sukhasana", level: 1, holdSeconds: 30,
            gradient: [.teal, .mint], category: .flexibility,
            focusZones: [.back, .shoulders], arcPhase: .warmup
        ),
        YogaPose(
            key: "low_lunge", sanskrit: "Anjaneyasana", level: 1, holdSeconds: 30,
            gradient: [.orange, .pink], category: .strength,
            focusZones: [.hips, .hamstrings], arcPhase: .main
        ),
        YogaPose(
            key: "sphinx", sanskrit: "Salamba Bhujangasana", level: 1, holdSeconds: 40,
            gradient: [.yellow, .orange], category: .flexibility,
            focusZones: [.back, .shoulders], arcPhase: .warmup
        ),
        YogaPose(
            key: "standing_forward_fold", sanskrit: "Uttanasana", level: 1, holdSeconds: 40,
            gradient: [.blue, .cyan], category: .flexibility,
            focusZones: [.hamstrings, .back, .calm], arcPhase: .cooldown
        ),

        // MARK: Wave 5 Signature Studio Poses
        YogaPose(
            key: "butterfly", sanskrit: "Baddha Konasana", level: 1, holdSeconds: 45,
            gradient: [.mint, .teal], category: .restorative,
            focusZones: [.hips, .back, .calm], arcPhase: .cooldown
        ),
        YogaPose(
            key: "side_plank", sanskrit: "Vasisthasana", level: 2, holdSeconds: 25,
            gradient: [.orange, .teal], category: .strength,
            focusZones: [.core, .shoulders], arcPhase: .peak
        ),
        YogaPose(
            key: "warrior_iii", sanskrit: "Virabhadrasana III", level: 2, holdSeconds: 25,
            gradient: [.teal, .indigo], category: .balance,
            focusZones: [.core, .hips, .hamstrings], arcPhase: .peak
        ),
        YogaPose(
            key: "bow_pose", sanskrit: "Dhanurasana", level: 2, holdSeconds: 25,
            gradient: [.orange, .pink], category: .flexibility,
            focusZones: [.back, .shoulders, .hips], arcPhase: .peak
        ),
        YogaPose(
            key: "wide_legged_fold", sanskrit: "Prasarita Padottanasana", level: 1, holdSeconds: 40,
            gradient: [.cyan, .mint], category: .flexibility,
            focusZones: [.hamstrings, .hips, .back], arcPhase: .main
        ),
        YogaPose(
            key: "eagle_pose", sanskrit: "Garudasana", level: 2, holdSeconds: 30,
            gradient: [.purple, .teal], category: .balance,
            focusZones: [.shoulders, .hips, .core], arcPhase: .main
        )
    ]

    static let breathPatterns: [BreathPattern] = [
        BreathPattern(titleKey: "breath.box", inhale: 4, hold: 4, exhale: 4, rounds: 6, color: .cyan),
        BreathPattern(titleKey: "breath.deep", inhale: 5, hold: 2, exhale: 7, rounds: 5, color: .mint),
        BreathPattern(titleKey: "breath.fire", inhale: 2, hold: 0, exhale: 2, rounds: 14, color: .orange),
        BreathPattern(titleKey: "breath.relax_478", inhale: 4, hold: 7, exhale: 8, rounds: 4, color: .indigo),
        BreathPattern(titleKey: "breath.coherent", inhale: 5.5, hold: 0, exhale: 5.5, rounds: 6, color: .teal),
        BreathPattern(titleKey: "breath.alternate", inhale: 4, hold: 4, exhale: 6, rounds: 6, color: .purple)
    ]

    static let quests: [ChallengeQuest] = [
        ChallengeQuest(keyPrefix: "quest.1", duration: 11, icon: "flame.fill", palette: [.orange, .pink]),
        ChallengeQuest(keyPrefix: "quest.2", duration: 10, icon: "wind", palette: [.mint, .teal]),
        ChallengeQuest(keyPrefix: "quest.3", duration: 20, icon: "bolt.fill", palette: [.purple, .blue])
    ]

    /// Poses suitable for a given onboarding experience level (1...3).
    static func poses(forLevel level: Int) -> [YogaPose] {
        poses.filter { $0.level <= max(1, level) }
    }

    /// Convenience lookup used to localize a stored pose key for display.
    static func displayName(forKey key: String) -> String {
        poses.first(where: { $0.key == key })?.name ?? key
    }
}

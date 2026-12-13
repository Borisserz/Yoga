import Foundation

extension YogaPoseAIContent {
    static let enData: [String: AIPoseAnalysisData] = [
        "balasana": AIPoseAnalysisData(
            technique: "Rest your hips back onto your heels with your knees slightly apart. " +
                "Extend your arms forward, palms flat, or lay them beside your torso. " +
                "Let your forehead rest gently on the mat, completely releasing tension in your shoulders and lower back.",
            pros: ["Deeply relaxes the nervous system", "Gently stretches hips, thighs, and ankles", "Relieves neck and shoulder tension"],
            cons: ["Knee injury", "Pregnancy (late stages)", "Diarrhea"],
            targetedMuscles: ["Glutes", "Lower Back", "Shoulders"],
            aiTip: "Inhale into the back of your ribs, feeling your spine expand with each breath."
        ),
        "bridge": AIPoseAnalysisData(
            technique: "Lie on your back, bend your knees, and place feet flat on the floor hip-width apart. " +
                "Pressing into your feet and arms, lift your hips toward the ceiling. " +
                "Roll your shoulders underneath you and clasp your hands to lift higher.",
            pros: ["Strengthens glutes, hamstrings, and lower back", "Opens chests, neck, and spine", "Improves blood circulation"],
            cons: ["Recent neck or shoulder injury", "Severe back pain"],
            targetedMuscles: ["Glutes", "Hamstrings", "Erectors", "Chest"],
            aiTip: "Keep your thighs parallel. Do not let your knees splay outward as you lift your pelvis."
        ),
        "cat_cow": AIPoseAnalysisData(
            technique: "Begin on hands and knees. For Cow (Inhale): drop your belly toward the mat, lift your chest and chin, looking upward. " +
                "For Cat (Exhale): draw your belly button to your spine, round your back, and let your head release toward the floor.",
            pros: ["Warms up the spine and improves flexibility", "Synchronizes breath with movement", "Relieves stress and calms the mind"],
            cons: ["Recent neck injury (keep head aligned)", "Wrist sensitivity"],
            targetedMuscles: ["Spine", "Core", "Shoulders"],
            aiTip: "Initiate each movement from your tailbone, letting it ripple through your spine to your head."
        ),
        "cobra": AIPoseAnalysisData(
            technique: "Lie prone with tops of feet flat. Place hands under shoulders, elbows tucked close to your ribs. " +
                "Inhale, press into your hands, and lift your chest off the floor, keeping your lower body engaged and shoulders relaxed down.",
            pros: ["Strengthens the spine and back muscles", "Opens lungs and chest", "Gently engages the front body"],
            cons: ["Carpal tunnel syndrome", "Pregnancy", "Recent abdominal surgery"],
            targetedMuscles: ["Lower Back", "Shoulders", "Triceps", "Abs"],
            aiTip: "Use your back strength to lift rather than pushing up solely with your arms. Keep neck long."
        ),
        "corpse": AIPoseAnalysisData(
            technique: "Lie flat on your back, legs extended and slightly apart, feet splayed out. " +
                "Arms rest alongside your body, palms facing up. Close your eyes, slow your breathing, " +
                "and systematically release all muscle tension.",
            pros: [
                "Deeply calms the body and mind",
                "May support a slower, more relaxed feel",
                "Can ease tension, restlessness, and fatigue"
            ],
            cons: ["Severe back discomfort (use a bolster under knees)"],
            targetedMuscles: ["Whole Body (Relaxation)"],
            aiTip: "Let your body feel heavy, as if sinking into the earth, and clear your mind of all active thoughts."
        ),
        "downward_dog": AIPoseAnalysisData(
            technique: "Start on all fours, tuck your toes, and lift your hips up and back, forming an inverted 'V'. " +
                "Press firmly through your knuckles, extend your spine, and reach your heels down while pulling your belly in.",
            pros: [
                "Builds strength in arms, shoulders, and wrists",
                "Stretches calves, hamstrings, and shoulders",
                "Energizes the whole body"
            ],
            cons: [
                "Carpal tunnel syndrome",
                "High blood pressure (use caution; this is not medical advice)",
                "Late-term pregnancy"
            ],
            targetedMuscles: ["Hamstrings", "Calves", "Deltoids", "Triceps"],
            aiTip: "Prioritize a straight spine over straight legs; bend your knees if your lower back rounds."
        ),
        "tadasana": AIPoseAnalysisData(
            technique: "Stand with feet together or hip-width apart. Root down through all four corners of your feet. " +
                "Engage your thighs, draw your belly in, roll your shoulders back and down, " +
                "and reach the crown of your head upward.",
            pros: [
                "Improves posture and body alignment",
                "Strengthens thighs, knees, and ankles",
                "Centers mind and improves focus"
            ],
            cons: ["Headache", "Vertigo / low blood pressure"],
            targetedMuscles: ["Quadriceps", "Core", "Ankles"],
            aiTip: "Distribute your weight equally across both feet and feel space expanding between your vertebrae."
        ),
        "vrksasana": AIPoseAnalysisData(
            technique: "Shift your weight to your left leg. Place the sole of your right foot on your left inner ankle, " +
                "calf, or upper thigh (avoiding the knee). Bring your hands to heart center or reach them overhead like branches.",
            pros: [
                "Enhances physical balance and stability",
                "Strengthens tendons in feet and ankles",
                "Improves mental concentration"
            ],
            cons: ["Knee injury", "Recent ankle sprain"],
            targetedMuscles: ["Ankles", "Calves", "Adductors", "Core"],
            aiTip: "Find a non-moving point (Drishti) on the floor or wall in front of you to stabilize your gaze."
        ),
        "warrior_i": AIPoseAnalysisData(
            technique: "Step your left foot back about 3-4 feet, turning the heel in 45 degrees. " +
                "Bend your right knee directly over the ankle. Square your hips toward the front of the mat " +
                "and reach your arms overhead.",
            pros: [
                "Strengthens legs, ankles, and core",
                "Stretches groin, chest, and shoulders",
                "Increases stamina and confidence"
            ],
            cons: ["Heart conditions or high blood pressure", "Shoulder injury (keep hands on hips)"],
            targetedMuscles: ["Quadriceps", "Glutes", "Hip Flexors", "Shoulders"],
            aiTip: "Press firmly into the outer edge of your back foot to protect your back knee and align your hips."
        ),
        "warrior_ii": AIPoseAnalysisData(
            technique: "Step one foot back 3-4 feet, turning the foot 90 degrees out. " +
                "Bend the front knee to 90 degrees, keeping it aligned over the second toe. " +
                "Extend arms parallel to the floor, gazing over the front fingertips.",
            pros: [
                "Strengthens quadriceps, calves, and ankles",
                "Opens hips, groin, and chest",
                "Builds focus and physical endurance"
            ],
            cons: ["Recent knee surgery", "Chronic neck problems (do not turn head)"],
            targetedMuscles: ["Quadriceps", "Glutes", "Deltoids", "Adductors"],
            aiTip: "Keep your torso stacked directly over your pelvis; avoid leaning forward over the front knee."
        ),
        "boat": AIPoseAnalysisData(
            technique: "Sit on your sit bones. Lean back slightly, lift your legs, " +
                "and bend your knees or straighten them to a 45-degree angle. " +
                "Extend your arms parallel to the floor, chest lifted, and keep your core braced.",
            pros: [
                "Deeply strengthens abdominal muscles and hip flexors",
                "Improves balance and digestion",
                "Strengthens the spine"
            ],
            cons: ["Asthma", "Heart disease", "Lower back injury"],
            targetedMuscles: ["Rectus Abdominis", "Hip Flexors", "Spine Erectors"],
            aiTip: "Keep your collarbones wide and chest lifted. Avoid rounding your spine or collapsing your back."
        ),
        "plank": AIPoseAnalysisData(
            technique: "From all fours, step feet back so legs are fully extended. Align shoulders directly over wrists. " +
                "Keep your body in a straight line from head to heels, engaging your core, glutes, and thighs.",
            pros: [
                "Tones all major muscle groups",
                "Strengthens shoulders, chest, and arms",
                "Improves core stability and posture"
            ],
            cons: ["Carpal tunnel syndrome", "Recent wrist or shoulder injury"],
            targetedMuscles: ["Core", "Deltoids", "Pectorals", "Quadriceps"],
            aiTip: "Push the floor away with your hands, spreading your shoulder blades wide and squeezing your glutes."
        ),
        "seated_forward_bend": AIPoseAnalysisData(
            technique: "Sit tall with legs straight in front. Inhale, reach up. " +
                "Exhale, hinge at your hips and fold forward. Hold your feet, ankles, or shins, " +
                "keeping your spine long and shoulders relaxed.",
            pros: [
                "Stretches the entire back body and hamstrings",
                "Calms the mind and relieves mild anxiety",
                "May support a settled, easier belly feel"
            ],
            cons: ["Asthma", "Herniated disc in the spine"],
            targetedMuscles: ["Hamstrings", "Calves", "Spine Erectors"],
            aiTip: "Focus on drawing your chest toward your toes rather than your forehead toward your knees."
        ),
        "seated_twist": AIPoseAnalysisData(
            technique: "Sit with legs extended. Bend the right knee and place the foot outside the left thigh. " +
                "Inhale, lift your spine. Exhale, wrap your left arm around your right knee " +
                "and place right hand behind you, twisting gently.",
            pros: [
                "Increases spinal flexibility and mobility",
                "Stretches outer hips and glutes",
                "May leave the midsection feeling lighter"
            ],
            cons: ["Severe back or spine injury"],
            targetedMuscles: ["Obliques", "Gluteus Medius", "Spine Rotators"],
            aiTip: "Lengthen your spine upward on each inhale, and gently deepen the twist on each exhale."
        ),
        "triangle": AIPoseAnalysisData(
            technique: "Stand with feet wide. Turn one foot 90 degrees out. " +
                "Extend arms wide, reach forward over the front leg, and hinge down. " +
                "Place the bottom hand on your shin, block, or floor, and reach the top hand up.",
            pros: [
                "Stretches hips, groin, hamstrings, and chest",
                "Strengthens thighs, knees, and ankles",
                "Helps relieve back pain"
            ],
            cons: ["Low blood pressure / migraine", "Neck issues (look forward instead of up)"],
            targetedMuscles: ["Obliques", "Hamstrings", "Adductors", "Chest"],
            aiTip: "Imagine you are pressed flat between two panes of glass, keeping your hips and chest open."
        ),
        "utkatasana": AIPoseAnalysisData(
            technique: "Stand tall. Inhale and reach your arms up. Exhale, bend your knees, " +
                "and lower your hips as if sitting back into an invisible chair. " +
                "Keep your weight in your heels and lift your torso.",
            pros: [
                "Strengthens calves, ankles, thighs, and spine",
                "Stretches shoulders and chest",
                "Gently opens the front body and breath"
            ],
            cons: ["Chronic knee pain", "Insomnia / headaches"],
            targetedMuscles: ["Quadriceps", "Glutes", "Ankles", "Erectors"],
            aiTip: "Keep your lower belly drawn in to protect the lower back and prevent excessive arching."
        ),
        "bakasana": AIPoseAnalysisData(
            technique: "Squat down, place hands flat on the floor shoulder-width apart. Place knees high up on your triceps. " +
                "Shift your weight forward, lift one foot, then the other, balancing solely on your arms.",
            pros: [
                "Builds immense arm, wrist, and shoulder strength",
                "Develops deep core and abdominal control",
                "Improves balance and body confidence"
            ],
            cons: ["Carpal tunnel syndrome", "Pregnancy", "Wrist fracture or injury"],
            targetedMuscles: ["Triceps", "Anterior Deltoids", "Core", "Wrists"],
            aiTip: "Look forward, not down at the floor. Where your eyes look, your body will naturally balance."
        ),
        "camel": AIPoseAnalysisData(
            technique: "Kneel hip-width apart. Place hands on your lower back. Inhale, lift your chest, and gently arch back. " +
                "If accessible, reach down to grab your heels, keeping hips aligned directly over your knees.",
            pros: [
                "Opens the entire front body and chest",
                "Stretches deep hip flexors",
                "Improves spinal extension and flexibility"
            ],
            cons: ["Serious back or neck injury", "High or low blood pressure"],
            targetedMuscles: ["Pectorals", "Rectus Abdominis", "Hip Flexors", "Quads"],
            aiTip: "Press your hips forward to keep them stacked over your knees. Protect your neck by keeping chin tucked."
        ),
        "half_moon": AIPoseAnalysisData(
            technique: "From a standing position, place one hand on the floor/block ahead of your foot. " +
                "Lift your back leg parallel to the floor, open your hips and torso sideways, " +
                "and reach the top hand toward the sky.",
            pros: [
                "Improves leg stability and single-leg balance",
                "Opens chest, shoulders, and hips",
                "Strengthens thighs and ankles"
            ],
            cons: ["Vertigo or dizziness", "Recent knee or ankle injuries"],
            targetedMuscles: ["Gluteus Medius", "Hamstrings", "Ankles", "Core"],
            aiTip: "Engage the foot and quad of the lifted leg to act as a counter-weight, stabilizing your stance."
        ),
        "pigeon": AIPoseAnalysisData(
            technique: "From all fours, slide your right knee forward behind your right wrist, angling the right shin. " +
                "Extend your left leg straight back. Align your hips square, and gently lower your torso forward.",
            pros: [
                "Deeply opens the hip joints and outer glutes",
                "Releases deep mental and physical stress",
                "Stretches the piriformis muscle"
            ],
            cons: ["Knee injury", "Sacroiliac (SI) joint issues"],
            targetedMuscles: ["Gluteus Maximus", "Piriformis", "Psoas", "Groin"],
            aiTip: "Keep your hips level. Put a cushion or block under the hip of the bent leg if it floats high."
        )
    ]

    static let enCategoryData: [PoseCategory: AICategoryAnalysisData] = [
        .strength: AICategoryAnalysisData(
            description: "Strength yoga activates deep stabilizing muscle fibers, building a firm core and joint support " +
                "using your own body weight. It fires up metabolism and improves overall physical endurance.",
            technique: "AI Technique Guidelines: Maintain control of your bandhas (pelvic floor and core locks), " +
                "stabilize your hips and shoulders in weight-bearing planks. " +
                "Keep a slow, steady breath; do not hold your breath during peak stress.",
            posesOverview: "Poses (Bridge, Warrior I & II, Boat, Plank, Chair, Crow) are designed to target explosive " +
                "and static power in your arms, core, and legs."
        ),
        .flexibility: AICategoryAnalysisData(
            description: "Flexibility practices focus on safely extending joint range of motion, muscle elasticity, " +
                "and releasing physical tension. Many people notice freer movement over time — not a medical treatment.",
            technique: "Practice tips: Allow your body to sink and lengthen on slow, complete exhalations. " +
                "Avoid jerky movements or pushing through sharp pain. Use blocks or straps to maintain a flat back in folds.",
            posesOverview: "Poses (Cat-Cow, Cobra, Downward Dog, Seated Forward Fold, Seated Twist, Triangle, Camel, Pigeon) " +
                "elongate the spine and release compression in the hip joints."
        ),
        .balance: AICategoryAnalysisData(
            description: "Balancing poses train your proprioception (sense of body position in space) and neuromuscular coordination. " +
                "AI observations highlight the firing of foot arches and deep core muscles to stabilize the body.",
            technique: "AI Technique Guidelines: Lock your gaze on a single, stationary point (Drishti). " +
                "Distribute weight equally across the triangle of your standing foot (big toe, pinky toe, heel). " +
                "Keep your lower abdomen drawn in.",
            posesOverview: "Poses (Mountain, Tree, Crow, Half Moon) refine focus, build stabilizers in your lower body joints, " +
                "and cultivate mental stillness."
        ),
        .restorative: AICategoryAnalysisData(
            description: "Restorative yoga invites a quieter nervous-system state often described as 'rest and digest'. " +
                "Many people notice a calmer breath and lower felt stress — not a medical treatment.",
            technique: "Practice tips: Surrender muscular effort to gravity. " +
                "Extend your exhalations to be twice as long as your inhalations. " +
                "Ensure the body is fully warm and comfortable with bolsters.",
            posesOverview: "Poses (Child's Pose, Savasana) focus on deep relaxation, mental release, " +
                "and integrating the benefits of the active workout."
        )
    ]
}

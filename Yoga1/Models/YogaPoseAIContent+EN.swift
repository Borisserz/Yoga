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
        ),
        "thread_the_needle": AIPoseAnalysisData(
            technique: "From tabletop, slide your right arm underneath your left arm with palm facing up. " +
                "Rest your right shoulder and temple gently on the mat while keeping your hips stacked above your knees.",
            pros: ["Releases deep tension between shoulder blades", "Mobilizes thoracic spine and neck", "Counteracts rounded desk posture"],
            cons: ["Acute shoulder or rotator cuff injury", "Knee sensitivity (pad knees with a blanket)"],
            targetedMuscles: ["Posterior Deltoids", "Rhomboids", "Thoracic Spine", "Upper Trapezius"],
            aiTip: "Press lightly into your supporting hand to control the rotation instead of forcing your shoulder down."
        ),
        "puppy_pose": AIPoseAnalysisData(
            technique: "Keep your hips aligned directly over your knees as you walk your hands forward on the mat. " +
                "Melt your chest and forehead toward the floor while lengthening through both armpits.",
            pros: ["Opens tight shoulders and upper back", "Elongates spine without loading wrists", "Calms breath and eases stiffness"],
            cons: ["Recent shoulder dislocation or impingement", "Knee discomfort"],
            targetedMuscles: ["Latissimus Dorsi", "Anterior Deltoids", "Thoracic Spine", "Chest"],
            aiTip: "Keep your lower ribs gently drawn in so the opening stays in your shoulders rather than dumping into the lower back."
        ),
        "lizard_lunge": AIPoseAnalysisData(
            technique: "From a low lunge, walk your front foot slightly outward toward the edge of the mat and bring both hands inside the foot. " +
                "Stay on palms or lower to forearms while letting your hips sink gradually.",
            pros: ["Deeply stretches hip flexors, groin, and hamstrings", "Prepares hips for deeper mobility", "Relieves tightness from sitting"],
            cons: ["Acute groin strain", "Knee pain on the back leg"],
            targetedMuscles: ["Psoas", "Adductors", "Hamstrings", "Glutes"],
            aiTip: "Keep your front knee tracking over your ankle and rest on blocks under your hands if your back rounds."
        ),
        "malasana": AIPoseAnalysisData(
            technique: "Stand with feet wider than hip-width, toes turned slightly out. Bend your knees and lower your hips into a deep squat. " +
                "Bring palms together at heart center and press elbows gently against inner knees.",
            pros: ["Improves ankle, knee, and hip joint mobility", "Decompresses the lower back", "Strengthens calves, glutes, and pelvic floor"],
            cons: ["Acute knee meniscus injury", "Tight ankles (place a folded towel under heels)"],
            targetedMuscles: ["Adductors", "Glutes", "Ankles", "Lower Back"],
            aiTip: "Lift your chest toward your thumbs to keep your spine long rather than collapsing forward."
        ),
        "happy_baby": AIPoseAnalysisData(
            technique: "Lie on your back and draw both knees toward your armpits. Hold the outer edges of your feet or ankles, " +
                "keeping your shins vertical and your tailbone heavy on the mat.",
            pros: ["Decompresses lower spine and sacrum", "Opens tight inner hips and hamstrings", "Soothes the nervous system before rest"],
            cons: ["Knee injury", "Late-stage pregnancy"],
            targetedMuscles: ["Adductors", "Hamstrings", "Lower Back", "Pelvic Floor"],
            aiTip: "If your shoulders lift off the mat, hold behind your thighs or shins so your neck and spine stay relaxed."
        ),
        "supine_twist": AIPoseAnalysisData(
            technique: "Lie on your back, draw your right knee in, and guide it gently across your body to the left. " +
                "Extend your right arm wide and keep both shoulder blades heavy against the floor.",
            pros: ["Releases tension along the entire spine", "Stretches outer hips, glutes, and chest", "Encourages slow restorative breathing"],
            cons: ["Acute lumbar disc herniation", "Spinal surgery recovery"],
            targetedMuscles: ["Obliques", "Gluteus Medius", "Erector Spinae", "Pectorals"],
            aiTip: "Prioritize keeping your opposite shoulder grounded over forcing your knee all the way to the floor."
        ),
        "legs_up_wall": AIPoseAnalysisData(
            technique: "Sit close to a wall, swing your legs smoothly up against it as you recline onto your back. " +
                "Rest arms comfortably out to the sides with palms up and soften your jaw and eyes.",
            pros: ["Gently eases heavy legs and tired feet", "Supports calm parasympathetic relaxation", "Lengthens hamstrings with zero strain"],
            cons: ["Glaucoma or untreated severe hypertension", "Neck discomfort"],
            targetedMuscles: ["Hamstrings", "Calves", "Lower Back"],
            aiTip: "Slide your hips a few inches away from the wall if your hamstrings feel tight so your lower back rests comfortably."
        ),
        "neck_release": AIPoseAnalysisData(
            technique: "Sit tall with shoulders dropped away from your ears. Gently tilt your right ear toward your right shoulder, " +
                "and reach your opposite fingertips softly toward the floor to deepen the lateral stretch.",
            pros: ["Eases stiffness in neck and upper trapezius", "Reduces desk-related shoulder tension", "Encourages calmer unhurried breathing"],
            cons: ["Acute cervical disc injury or vertigo", "Stop immediately if numbness or tingling occurs"],
            targetedMuscles: ["Upper Trapezius", "Levator Scapulae", "Sternocleidomastoid"],
            aiTip: "Let gravity do the work—avoid pulling hard on your head with your hand."
        ),
        "seated_side_stretch": AIPoseAnalysisData(
            technique: "Sit cross-legged with both sit bones grounded. Place your right hand beside your hip and sweep your left arm overhead, " +
                "lengthening evenly through both sides of your waist.",
            pros: ["Opens intercostal muscles to deepen breath", "Stretches obliques, lats, and shoulders", "Relieves mid-back stiffness"],
            cons: ["Shoulder impingement (keep top elbow softly bent)", "Hip discomfort (sit on a cushion)"],
            targetedMuscles: ["Obliques", "Latissimus Dorsi", "Intercostals", "Shoulders"],
            aiTip: "Keep your opposite hip anchored down so the stretch opens the side ribs instead of tipping over."
        ),
        "low_lunge": AIPoseAnalysisData(
            technique: "Step one foot forward between your hands and lower your back knee onto the mat. " +
                "Stack your front knee over the ankle, engage your core, and lift your torso and arms overhead.",
            pros: ["Lengthens tight hip flexors and quadriceps", "Builds lower-body stability and strength", "Opens chest and counters slumped posture"],
            cons: ["Knee sensitivity (pad back knee)", "Shoulder strain (keep hands at heart center)"],
            targetedMuscles: ["Hip Flexors", "Quadriceps", "Glutes", "Core"],
            aiTip: "Gently draw your tailbone down and engage your back glute to feel a clean stretch in the front hip."
        ),
        "sphinx": AIPoseAnalysisData(
            technique: "Lie on your stomach with legs extended. Prop onto your forearms with elbows directly beneath your shoulders. " +
                "Press forearms down, draw your chest forward, and soften your glutes.",
            pros: ["Gently strengthens spinal extensors", "Counters forward-hunched desk posture", "Offers a mild, accessible chest opener"],
            cons: ["Acute lower back pain", "Pregnancy"],
            targetedMuscles: ["Erector Spinae", "Chest", "Anterior Deltoids", "Upper Back"],
            aiTip: "Think of pulling the mat backward with your forearms to lengthen your lower back rather than compressing it."
        ),
        "standing_forward_fold": AIPoseAnalysisData(
            technique: "Stand with feet hip-width apart and knees softly bent. Hinge forward from your hip creases, " +
                "letting your torso drape toward your thighs and releasing the weight of your head and neck.",
            pros: ["Lengthens hamstrings, calves, and lower back", "Soothes the mind and relieves fatigue", "Decompresses the spine with gravity"],
            cons: ["Acute lumbar disc issues", "Dizziness or low blood pressure (rise slowly)"],
            targetedMuscles: ["Hamstrings", "Calves", "Erector Spinae", "Glutes"],
            aiTip: "Bend your knees generously until your belly rests near your thighs, letting your spine hang long."
        ),
        "butterfly": AIPoseAnalysisData(
            technique: "Sit upright on your sit bones and bring the soles of your feet together in front of your pelvis. " +
                "Let your knees fall gently outward toward the mat while lightly holding your ankles with a tall spine.",
            pros: ["Gently opens inner hips and groin", "Relieves lower back tension", "Calms breathing and prepares for rest"],
            cons: ["Acute knee or groin strain (place pillows under knees)"],
            targetedMuscles: ["Adductors", "Inner Hips", "Lower Back"],
            aiTip: "Sit on a folded blanket if your lower back rounds so your spine stays light and upright."
        ),
        "side_plank": AIPoseAnalysisData(
            technique: "From Plank, shift your weight onto one hand directly beneath your shoulder and stack your feet on their outer edges. " +
                "Lift your hips high into one straight diagonal line and reach your top arm straight toward the ceiling.",
            pros: ["Deeply strengthens obliques and lateral core", "Builds shoulder and wrist stability", "Improves full-body balance"],
            cons: ["Wrist or shoulder injuries (lower bottom knee to the mat)"],
            targetedMuscles: ["Obliques", "Core", "Shoulders", "Glutes"],
            aiTip: "Press firmly through the base of your fingers and lift your bottom waist slightly higher."
        ),
        "warrior_iii": AIPoseAnalysisData(
            technique: "Root firmly through one standing foot, hinge smoothly forward from your hips, and float your back leg parallel to the floor. " +
                "Extend both arms forward in one long horizontal line with your torso and lifted leg.",
            pros: ["Strengthens standing leg, glutes, and ankles", "Sharpens balance and core control", "Tones back and posterior chain"],
            cons: ["Recent ankle sprain", "High blood pressure (keep hands at heart center)"],
            targetedMuscles: ["Glutes", "Hamstrings", "Core", "Erector Spinae", "Ankles"],
            aiTip: "Keep your lifted toes pointing straight down to the mat so both hips stay square and level."
        ),
        "bow_pose": AIPoseAnalysisData(
            technique: "Lie on your belly, bend both knees, and reach back to clasp the outer edges of your ankles. " +
                "On an inhale, gently press your feet into your hands to lift your chest and thighs into a smooth bow arc.",
            pros: ["Opens chest, shoulders, and hip flexors", "Strengthens upper and lower back", "Counters desk posture"],
            cons: ["Lower back or neck injuries", "Pregnancy", "Recent abdominal surgery"],
            targetedMuscles: ["Erector Spinae", "Chest", "Quadriceps", "Glutes", "Shoulders"],
            aiTip: "Keep your knees hip-width apart and gaze softly forward rather than cranking your neck upward."
        ),
        "wide_legged_fold": AIPoseAnalysisData(
            technique: "Step your feet wide apart along the mat with toes slightly turned in. Hinge forward from the hip creases " +
                "with a long flat back, placing your palms on the mat beneath your shoulders and letting your neck release.",
            pros: ["Deeply stretches hamstrings and inner thighs", "Decompresses the spine", "Quiets nervous tension"],
            cons: ["Acute hamstring tear", "Uncontrolled high blood pressure (rise slowly)"],
            targetedMuscles: ["Hamstrings", "Adductors", "Calves", "Lower Back"],
            aiTip: "Shift your weight slightly forward toward the balls of your feet to keep hips stacked over ankles."
        ),
        "eagle_pose": AIPoseAnalysisData(
            technique: "Bend your standing knee slightly and wrap your opposite thigh smoothly over it, hooking the foot behind your calf if comfortable. " +
                "Cross your arms at the elbows in front of your chest, bringing palms together while lifting elbows to shoulder height.",
            pros: ["Opens tight upper back and shoulder blades", "Builds single-leg balance and focus", "Strengthens calves and ankles"],
            cons: ["Knee or shoulder injuries (tap top toes to mat for support)"],
            targetedMuscles: ["Shoulders", "Upper Back", "Quadriceps", "Calves", "Core"],
            aiTip: "Lift your elbows gently away from your chest while softening the tops of your shoulders down."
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

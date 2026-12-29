# PowerShell Script to Capture All GymBuddy Screens for Play Store Listing
$device = "3086027538000H5"
$outputDir = "K:\gymbuddy\playstore_screenshots"

if (-not (Test-Path $outputDir)) {
    New-Item -ItemType Directory -Force -Path $outputDir | Out-Null
}

function Apply-DemoMode {
    adb -s $device shell settings put global sysui_demo_allowed 1 2>&1 | Out-Null
    adb -s $device shell am broadcast -a com.android.systemui.demo -e command enter 2>&1 | Out-Null
    adb -s $device shell am broadcast -a com.android.systemui.demo -e command clock -e hhmm 1200 2>&1 | Out-Null
    adb -s $device shell am broadcast -a com.android.systemui.demo -e command battery -e level 100 -e plugged false 2>&1 | Out-Null
    adb -s $device shell am broadcast -a com.android.systemui.demo -e command network -e wifi show -e level 4 2>&1 | Out-Null
    adb -s $device shell am broadcast -a com.android.systemui.demo -e command notifications -e visible false 2>&1 | Out-Null
}

function Snap-Screen($filename) {
    Apply-DemoMode
    Start-Sleep -Milliseconds 400
    $remotePath = "/sdcard/$filename"
    $localPath = Join-Path $outputDir $filename
    adb -s $device shell screencap -p $remotePath
    adb -s $device pull $remotePath $localPath 2>&1 | Out-Null
    Write-Host "Captured: $filename"
}

function Tap($x, $y, $delay = 800) {
    adb -s $device shell input tap $x $y
    Start-Sleep -Milliseconds $delay
}

function Key-Back($delay = 700) {
    adb -s $device shell input keyevent 4
    Start-Sleep -Milliseconds $delay
}

function Swipe-Up($delay = 800) {
    adb -s $device shell input swipe 540 1800 540 600 400
    Start-Sleep -Milliseconds $delay
}

function Swipe-Down($delay = 800) {
    adb -s $device shell input swipe 540 600 540 1800 400
    Start-Sleep -Milliseconds $delay
}

Write-Host "Starting GymBuddy Play Store Screenshot Capture..."

# Make sure GymBuddy is in foreground
adb -s $device shell monkey -p com.gymbuddy.application -c android.intent.category.LAUNCHER 1 2>&1 | Out-Null
Start-Sleep -Seconds 2

# Reset to Home Screen: tap Home Tab (x=140, y=2220) twice to reset scroll
Tap 140 2220 500
Tap 140 2220 800
# Scroll to very top
Swipe-Down 500
Swipe-Down 500

# 01 - Home Dashboard
Snap-Screen "01_Home_Dashboard.png"

# 02 - Home Scrolled (Routines & Featured)
Swipe-Up 800
Snap-Screen "02_Home_Routines_Featured.png"

# Scroll back to top
Swipe-Down 600
Swipe-Down 600

# 03 - Quick Hub Modal (Tap grid icon at 970, 170)
Tap 970 170 800
Snap-Screen "03_GymBuddy_Hub.png"

# 04 - Gym Tools & Calculators Hub (Tap item 1 at 500, 1485)
Tap 500 1485 1000
Snap-Screen "04_Gym_Tools_Hub.png"

# 05 - One Rep Max Calculator (Item 1 in Tools: 540, 750)
Tap 540 750 900
Snap-Screen "05_One_Rep_Max_Calculator.png"
Key-Back 700

# 06 - Barbell Plate Loader (Item 2 in Tools: 540, 1080)
Tap 540 1080 900
Snap-Screen "06_Plate_Calculator.png"
Key-Back 700

# 07 - Warmup Sets Ramp (Item 3 in Tools: 540, 1410)
Tap 540 1410 900
Snap-Screen "07_Warmup_Calculator.png"
Key-Back 700

# 08 - Calories & Macros TDEE (Item 4 in Tools: 540, 1740)
Tap 540 1740 900
Snap-Screen "08_Calorie_Macro_Calculator.png"
Key-Back 700

# 09 - Body Fat % (Item 5 in Tools: 540, 2070)
Tap 540 2070 900
Snap-Screen "09_Body_Fat_Calculator.png"
Key-Back 700

# Swipe up in Tools Hub to reveal BMI and Strength Score
Swipe-Up 800
# BMI & Ideal Weight is now visible around 540, 950
Tap 540 950 900
Snap-Screen "10_BMI_Calculator.png"
Key-Back 700

# Strength Score is now visible around 540, 1280
Tap 540 1280 900
Snap-Screen "11_Strength_Score_Calculator.png"
Key-Back 700

# Back to Home
Key-Back 700

# Open Quick Hub again to access Achievements & Badges (Item 2 at 500, 1710)
Tap 970 170 800
Tap 500 1710 1000
Snap-Screen "12_Achievements_Badges.png"
Key-Back 700

# Open Quick Hub again to access Quick Log Exercise (Item 3 at 500, 1900)
Tap 970 170 800
Tap 500 1900 1000
Snap-Screen "13_Quick_Log_Exercise.png"
Key-Back 700

# 14 - Workout Templates / Routines: Tap "START WORKOUT" on Home (330, 356)
Tap 330 356 1200
Snap-Screen "14_Workout_Templates.png"

# In Templates, tap on first template or start custom workout to open Active Workout Logger
# Tap "Push Day" or similar template at 540, 600 or "Start Blank Workout"
Tap 540 600 1200
Snap-Screen "15_Active_Workout_Logger.png"

# Tap "Add Exercise" button inside Logger (e.g. at 540, 1600 or similar)
# We will verify Logger coordinates
Key-Back 700
# In case of discard confirmation dialog
Tap 750 1350 500
Key-Back 700

# 16 - Exercise Library: From Home, tap Exercises (725, 645) or browse all
Tap 140 2220 600
Tap 725 645 1000
Snap-Screen "16_Exercise_Library.png"

# Tap first exercise in library (e.g., Barbell Bench Press) at 540, 600
Tap 540 600 1000
Snap-Screen "17_Exercise_Detail_BenchPress.png"
Key-Back 700
Key-Back 700

# 18 - History Screen (Tab 2: 320, 2220)
Tap 320 2220 1000
Snap-Screen "18_Workout_History.png"

# 19 - Statistics & Analytics Screen (Tab 3: 500, 2220)
Tap 500 2220 1000
Snap-Screen "19_Statistics_Analytics.png"

# In Statistics, tap "Interactive Muscle Map" / "Full Body Analysis" if available
# We will test tap on muscle progress
Swipe-Up 800
Snap-Screen "20_Statistics_Anatomy_Heatmap.png"
Swipe-Down 600

# 21 - Calendar Screen (Tab 4: 680, 2220)
Tap 680 2220 1000
Snap-Screen "21_Consistency_Calendar.png"

# 22 - Settings Screen (Tab 5: 860, 2220)
Tap 860 2220 1000
Snap-Screen "22_Settings_Screen.png"

# In Settings, tap "Our Apps" (around 540, 1650 or similar)
Swipe-Up 600
Snap-Screen "23_Settings_Scrolled.png"

Write-Host "Completed screenshot batch!"

# Fieldline NBA 1.0

For Apple silicon Macs running macOS 14 or later. Unzip and open Fieldline NBA.app. This local build is ad hoc signed and has not been notarized. Internet access is required. No credentials are required. The NFL app is separate.

Choose a date and a matchup. The schedule uses Eastern dates and tip times use your Mac's time zone. The refresh arrow reloads the schedule and selected game. Recent completed box scores are cached in memory. Live checks the selected matchup every 30 seconds until final. Actual shows reported quarter scores, opening points and individual lines in orange. Refs shows the published crew when available. Turn on All players for the full list of recent participants. JPEG saves or shares the full matchup with your current switches. Wait for the loading message to clear before exporting.

## Reading the estimates

The model averages each team's scoring and its opponent's points allowed over up to 15 earlier regular season games in the same season, including overtime. It adds 1.1 points to the home side and subtracts 1.1 from the visitors at non-neutral venues. Less than 36 hours between tips costs one point. Live adds the current score to expected remaining production using a 48-minute baseline and five-minute overtime periods. The model ignores possession, intentional fouling, additional overtime risk and lineup changes. Winner and line estimates use normal distributions with assumed standard deviations of 13 points for margin and 18 for total, scaled by remaining time. Lines can change and are not archived opening lines. Integer lines do not model pushes separately.

Player rows show recent frequencies from up to eight preceding games per team. First points include free throws. GP counts available appearances. The default top five are ranked by total points over those games. Players without recent minutes can be absent, and traded or unavailable players can appear. First-scoring rates use team games with opening scoring data. Recorded points, rebounds, assists and made threes are shown when available. Officials and injuries are informational. Arena weather is omitted.

These are experimental estimates without a verified accuracy rate. Historical views are reconstructions using currently available data. ESPN public feeds can change, lag or omit data. Check that the displayed time is current. 

## Source

With Xcode command line tools installed, run ./script/build_and_run.sh from the repository root to rebuild and launch. Run swift test for model checks. Set NBA_EXPORT to an absolute output JPEG path to include the network and rendering test.

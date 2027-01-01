# Fieldline NBA 1.1

Open Fieldline NBA.app on an Apple silicon Mac with macOS 14 or later. The app is ad hoc signed and has no Apple notarization. This project is independent of Fieldline NFL.

## Using the app

- Pick a schedule date. Today rolls over at 5 a.m. Eastern, so late West Coast games stay on screen. Tip times display in the Mac's local time zone. The next and previous arrows move one day. Internet access is required for matchups. Season replay runs locally.
- The menu under Saved picks changes the model. All history is the default. Current season starts from league average and uses only the selected season to date. Adaptive gives recent games more influence. The gap compares away win estimates under All history and Adaptive. Earlier versions offered 3, 5 and 10 seasons, which gave the same forecasts as All history.
- Gold marks regular-season favorites at 70% or more in both the selected and All history ratings, with at least four games per team that season. Experimental, referee and lineup changes cannot promote an otherwise ineligible pick. The first visit draws a gold trail. Reduce Motion and JPEG use a static outline. The badge applies only to picking a winner, never a spread, player or total.
- Live checks before tip every 30 seconds, during play every 12 seconds, and every 5 seconds within 10 points in the last two minutes of the fourth or overtime. Requests take additional time and feeds can lag. Actual shows scores by quarter, the first points, box scores and players with four or more fouls. It also marks the final score in orange on the projected score line. That line shows the margin: the middle is a tie and each end is a win by 30 or more. Possession estimates are approximate.
- Refs opens a card for each official, the crew's Last Two Minute history and the game totals described in [the referee notes](Research/README.md). Inspect a name to explore. Adjust margin is a separate switch, off by default. The assignment may be unavailable until game day. Use the NBA assignments link for the official posting.
- Experimental load applies separate home and away schedule penalties to the margin. Back-to-back costs 1.4 points, three games in four days costs another 0.7, and four in six costs another 0.45. These are illustrative assumptions. Replay compares them with the baseline.
- Lineup is an optional scenario. Reported Out players default to absent. In Player trends, check a box to mark a player absent or clear it to include the player. All players expands the recent rotation. The app subtracts 22% of recent points per team game above five for each absent player, capped at nine per team. Only players with recent box scores affect the estimate. This is a sensitivity check without replacement or matchup modeling. Overrides reset on matchup reload and do not enter historical replay.
- Save pick before scheduled tip to freeze the score, probabilities, settings and available lines. One per game. Revisit a final, use Check result or sync season results to grade. The original home handicap and total are retained. Local storage lives in ~/Library/Application Support/FieldlineNBA.
- JPEG saves or shares the full selected dashboard with the active switches, selected referee and player expansion. It excludes navigation. No image is sent automatically.

## Data and method

The bundled history includes 19,583 regular-season finals from 2010–11 through December 26, 2026. Sync season results requests the displayed season's 30 team schedules. It adds new scores to the local archive. It does not replace the historical box-score files. Opening matchups also incorporates available recent team results. Newly collected scores without pace data use estimated pace. Official coverage outside the snapshot depends on completed summaries loaded locally. For a complete season update before comparing picks, use Sync season results.

The model updates attack and defense relative to opponent strength using points per 100 estimated possessions. Pace uses field goal attempts plus 0.44 times free throw attempts, minus offensive rebounds, plus turnovers. Missing or implausible pace falls back to the matchup estimate. Ratings regress toward league average between seasons. Non-neutral home advantage is 2.2 points. The recent form bars show up to 15 games. Player percentages describe up to eight preceding games per team. They are historical frequencies. They can include traded or unavailable players.

Score ranges assume a normal distribution with standard deviations of 13 points for margin and 18 for totals. Live adds expected remaining production to the score and uses observed pace after six minutes, a small late possession adjustment when reported, and five-minute overtime periods. Additional overtime, stoppages and intentional fouling are not simulated. Pregame figures on a live screen are reconstructions using available information. Only saved picks are frozen.

## Replay

With All history and optional switches off, 2023–24 through 2025–26 produced 2,461 correct calls out of 3,690 (66.7%). Gold had 1,107 of 1,390 (79.6%). A plain 70% cutoff had 1,143 of 1,435 (79.7%). In 2026–27 through December 26 the baseline had 297 of 465 (63.9%) and Gold had 108 of 151 (71.5%). These are retrospective results with prior-day ratings. They do not establish future accuracy. Replay uses no historical injury guesses or market prices. Grading for spreads and totals uses saved lines only.

## Build

From the project root with Xcode command line tools installed, run ./script/build_and_run.sh --build to create outputs/Fieldline NBA.app. Run swift test -c release for model checks. Set NBA_EXPORT to an absolute JPEG path to include the ESPN integration and rendering test. NBA_FIXTURES optionally selects a directory containing saved ESPN scoreboard, game summaries named by event ID and team schedules named by team ID.

## iPhone

An iPhone version lives in the iOS folder. See iOS/README.md to put it on TestFlight.

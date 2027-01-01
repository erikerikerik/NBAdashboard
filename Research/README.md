# Reading the NBA referee panel

## Official cards

Each card counts calls credited to that official in the NBA's 2025–26 regular-season play-by-play, which names an official on 50,170 of 50,190 fouls. The cards cover the full season whichever date is selected. The label reads more or fewer when an official is at least one foul per game from the league rate. Under 20 games reads Small sample.

We kept only traits that persist. Splitting each official's games in half, the two halves correlate at 0.83 for fouls per game, 0.68 for the shooting share, 0.63 for technicals and 0.55 for travels, across 68 officials with at least 35 games. The home team's share of fouls (0.10), fourth-quarter share (0.09) and close late fouls (0.12) did not persist, so they are not shown.

## Last Two Minute reports

The NBA grades calls and non-calls in close finishes. The panel counts incorrect calls plus incorrect non-calls in 2,123 reviewed games from 2020–21 through May 13, 2025, using only games before the selected date. A game counts once if any listed official worked it. Grades belong to the crew and do not identify who erred.

## Game totals

The selected column includes games with the inspected official, or at least one of the assigned crew. Each game counts once even if two or three members worked together. The other column excludes every game in the selected group. Both samples use the current and four earlier seasons through the prior day, within available data. An asterisk marks fewer than 20 observations. The comparisons are descriptive and do not adjust for differences in opponents or team style.

1. **Team.** Each current team's average fouls charged minus its opponent's in those games. Positive means more fouls against the named team.
2. **Game type.** Combined fouls per game in ordinary regular-season games, games labeled NBA Cup or In-Season Tournament, and play-in or playoff games. Missing Cup labels can leave a game in the regular-season group.
3. **Free throws.** Attempts per game and the home-minus-away difference. Intentional fouls and attacking style can influence both.

Home win rates by official and by venue were removed. Home win rate by official did not persist (0.04), and venue mostly reflects the local team. The optional prediction adjustment uses a separate calculation. Each official needs 40 previous non-neutral regular-season assignments. For each game we subtract the All history model's expected home margin from the actual margin and clip that residual to ±25. Sum those residuals and divide by the number of games plus 200 to temper noisy estimates. Cap at ±1 point and average across the assigned officials. Neutral sites receive zero. Assignment records on historical games can be more complete than information available before tip.

## Independent checks

[NBAstuffer's 2026–27 tables](https://www.nbastuffer.com/2026-2027-nba-referee-stats/) separate crew chiefs and crew. Cross-checking local season totals through December 26 against the table viewed December 28 yielded matching game counts and home win rates for James Capers (13 of 24), Eric Dalen (16 of 24) and Evan Scott (6 of 16). Mitchell Ervin's two roles combined to 15 of 25, matching the local result. These are spot checks, not independent game samples. [DonaghyEffect](https://www.donaghyeffect.com/nba/referees) separately tracks calls attributed to officials when available. Fieldline does not import those individual attributions.

[Implicit Biases in Refereeing](https://arxiv.org/abs/2210.13687) reports stronger home effects in some playoff contexts. A [crowd study](https://journals.sagepub.com/doi/10.1177/15270025211073337) found no evidence that fans changed treatment in the critical regular-season situations examined. [A review of judgment bias](https://www.frontiersin.org/journals/psychology/articles/10.3389/fpsyg.2018.02637/full) explains why different foul counts do not prove officiating errors. None of these findings are converted into forecast weights.

## Reproduction

The derived files use [SportsDataverse hoopR NBA](https://github.com/sportsdataverse/hoopR-nba-data) season-level ESPN data. Obtain the files below for season-ending years 2011 to 2027 from [SportsDataverse releases](https://github.com/sportsdataverse/sportsdataverse-data/releases). Run build.py and wh.py in a folder containing those CSVs, and copy courts.tsv and whistle.tsv to the project root. Upstream corrections may change the counts.

| Release tag | File pattern |
| --- | --- |
| espn_nba_schedules | nba_schedule_YYYY.csv |
| espn_nba_team_boxscores | team_box_YYYY.csv |
| espn_nba_officials | officials_YYYY.csv |

For the cards, run `python3 Research/officials.py cdnnba_2025.csv L2M_stats_nba.csv courts.tsv whistle.tsv .` from the project root. The first file comes from [shufinskiy/nba_data](https://github.com/shufinskiy/nba_data) (Apache 2.0), which labels seasons by starting year. The second comes from [atlhawksfanatic/L2M](https://github.com/atlhawksfanatic/L2M) (MIT).

The 20,687-game referee archive includes games with a recorded official, fouls and free throws for both teams. The 19,583-game model archive excludes playoffs, exhibitions and Cup finals. Some seasons have incomplete fields, including missing pace data in 2017–18. Use the toggles in Season replay to reproduce the referee comparison with or without schedule load.

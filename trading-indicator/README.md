# TradingView indicators

- **`niko-pattern-drawer.pine`**: draws the patterns and tells you what they are doing. No trades. Start here.
- `niko-patterns.pine`: the older version with entries, stops and targets.

# Niko Pattern Drawer

![Preview](pattern-drawer-preview.png)

*Test drawing of 15m gold futures, not a TradingView screenshot.*

It runs both pattern finders at once: **BIG** (thick lines, larger patterns) and **small** (dashed lines, quicker patterns).
When both find the same pattern it is drawn once and marked "both sizes agree".

| On the chart | Meaning |
| --- | --- |
| Green / aqua / orange / purple lines | Ascending triangle / falling flag / rising flag / rising wedge |
| Blue or red arrow | The break to watch for. Direction only, not a price target. |
| Broke up / Broke down 3/4 | A candle closed past the line. 3 of 4 checklist items were true. Hover over it to see which. |
| Retest held | Price came back to the broken line and closed away from it |
| Back inside | The break failed |
| Bounce | Price bounced off triangle support |
| (not the usual way) | The pattern broke opposite to what it normally does |
| Faded lines | Finished patterns |

Checklist: with the 400 EMA trend, right side of the 9 EMA, good volume, in a session.

**The checklist is context, not a prediction.** In tests on 15m gold and silver, about 46% of breaks moved 3 ATR
in the break direction before moving 3 ATR against it. A 4/4 score (50%) was not reliably better than a low one.

To install, follow the steps below but paste in `niko-pattern-drawer.pine`. You can choose which events send alerts in settings.

---

# Niko Patterns (older version, with trades)

Finds four chart patterns and marks entries, stops and targets.

| Pattern | Signal |
| --- | --- |
| Ascending triangle | Buy the break up. If support breaks instead, sell after a retest. |
| Falling flag (includes falling wedges) | Buy the break up |
| Rising flag | Sell the break down |
| Rising wedge | Sell the break down |

## Install

1. Open a chart on tradingview.com in a computer browser and open the **Pine Editor**.
2. Delete what is there, paste in all of `niko-patterns.pine`, and click **Add to chart**.
3. Save it. It then shows up in the phone app under Indicators > My scripts.
4. Use the 15m or 1H chart.

For phone alerts: add an alert, pick **Niko Patterns** as the condition, then **Any alert() function call**.

## What has to be true for BUY / SELL

- A candle **closes** past the trendline.
- It is inside a session (Pacific time): Asia 18:00-00:00, London 00:00-06:30, New York 06:30-13:00.
- Volume is at least the 20-candle average.
- Price is on the right side of the 9 EMA, and not too far from the line.

If a break happens at a quiet time, the indicator waits up to 24 candles for these to line up.
If price closes back in the pattern first, it prints "Back inside" and gives no signal.

"Early buy" marks a bounce off triangle support before the break. It has no stop or target.

## Selective mode (15m only, on by default)

Bigger swings, trades only with the 400 EMA trend, a wider stop (4 ATR or more) and a 3x target.

Tuned on gold from January 2025 to May 2026, then tested once on data it had never seen. Results after 0.02% costs, in R:

| 15m data | Original | Selective |
| --- | --- | --- |
| Gold, tuning period | -76.2 (242 trades) | +44.4 (80 trades) |
| Gold futures, Jun-Nov 2026 (unseen) | -19.7 (85 trades) | -5.7 (24 trades) |
| Silver futures, Jun-Nov 2026 (unseen) | -31.2 (90 trades) | -11.8 (27 trades) |
| Gold token (PAXG), 2024 (unseen) | -71.4 (181 trades) | -9.3 (71 trades) |

It loses less mainly because it trades less. It is not a proven profitable 15m system.

## Good to know

- Signals never move or disappear. Trendlines do update while a pattern is forming.
- A swing is only confirmed 5 candles later (8 in selective mode), so very fast patterns are missed.
- The panel's net result assumes 0.02% cost per trade. Set it to match your broker.
- The stops and targets are defaults, not rules from the channel.
- This is a study tool, not financial advice.

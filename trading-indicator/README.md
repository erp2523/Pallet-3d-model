# Niko Patterns (TradingView indicator)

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

## Good to know

- Signals never move or disappear. Trendlines do update while a pattern is forming.
- A swing is only confirmed 5 candles later, so very fast patterns are missed.
- The panel's win/loss count leaves out spread, fees and slippage.
- The stop (behind the last 8 candles) and target (2x risk) are defaults, not rules from the channel.
- This is a study tool, not financial advice.

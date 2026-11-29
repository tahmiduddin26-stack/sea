# Retention and battle loop

Give the player a visible goal, a short challenge and a creature upgrade they can immediately try.
The working hypothesis is that repeated fusion loses its appeal when the next battle feels similar.
Measure the steps below before attributing the five-minute exit to a specific cause.

## Current build

- Slash deals 10% of the living team's combined attack as one hit.
- Brace reduces the next damaging enemy hit by up to 15% within five seconds.
- Each action has a separate 10-second cooldown that continues between battles.
- Both begin ready. The server validates the action and calculates its effect.
- Buttons show readiness and the remaining cooldown on keyboard, touch and controller.
- Recharge bars, gold ready outlines and a short chime make the next action easy to spot.

## Next changes to test

1. Make the first fusion lead directly into a short boss encounter.
   Preview the resulting creature and combined damage before confirming.
   After hatching, show one clear action to try the upgraded team.
2. Preview a guaranteed first-boss egg before the fight.
   Keep its initial hatch short enough to use during the same session.
3. Reveal one specific next creature and explain how to get it.
   Use an illustrated collection target with progress, then connect it to the next battle.
4. Add a readable enemy wind-up so Brace has an intentional timing window.
   Introduce it through one contextual prompt, then rely on the animation.
5. Measure how often players use a second assist within the same battle.
   The requested ten-second cooldown is the current setting.

## First-session targets

These are design targets for testing.

| Time | Payoff |
| --- | --- |
| 0–1 minute | Hatch a creature and win a short fight |
| 1–2 minutes | Use a battle assist and see its effect |
| 2–3 minutes | Fuse and immediately try the stronger team |
| 3–4 minutes | Beat the first boss and receive its promised egg |
| 4–5 minutes | Hatch the reward and choose the next creature goal |

## Measure

Track first hatch, first fight, first assist, first fusion, first boss victory,
reward hatch and the next activity started. Compare completion rates and elapsed
time between steps. Track the percentage still playing at 5 and 10 minutes,
median session length and next-day return rate.

Ship the battle assists first, then test the fusion-to-boss payoff as the next
change. Evaluate session length alongside progression and return rate.
Only the battle assists are included in this implementation.

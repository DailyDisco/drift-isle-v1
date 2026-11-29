# Content rating answers (IARC)

Every answer below is what the build actually contains. The expected outcome is the lowest
rating band on every board, which is right for a game with no combat, no peril and no user
interaction.

| question | answer | why |
|---|---|---|
| Violence | No | there is no combat, no damage, no death |
| Blood or gore | No | n/a |
| Fear or horror | No | night is dim, not frightening; no jump scares |
| Sexuality or nudity | No | n/a |
| Profanity | No | the strings file contains no profanity |
| Drugs, alcohol or tobacco | No | the soup pot and the peat fire are not substances |
| Gambling | No | no currency, no chance mechanics |
| Simulated gambling | No | n/a |
| User-generated content | No | single player, no chat, no sharing |
| Users can interact online | No | no network permission |
| Shares location | No | no location permission |
| Purchases | **Yes**, one-time unlock | Play Billing; the free trial is harbour, moor and the first ritual |
| Advertising | No | no ad SDK |
| Miscellaneous: other | No free-form text, no data collection | see data-safety.md |

## Notes

- Purchases is yes as of the 2026-11-29 decision. The rating band should not move, since a
  one-time unlock is not gambling and shows no storefront inside the game.
- The game does contain letters written by characters, which is narrative content, not
  user-generated content. Answer UGC as no.

# Requested karaoke songs

Keep the priority list ahead of the optional list when sourcing and reviewing recordings. For each proposed addition, confirm the performer and exact recording, then review the backing audio, pitch reference and lyric timing against that recording before publication. Use the [existing intake workflow](karaoke-content-ingestion.md).

## Priority

| Song | Performer or collection |
| --- | --- |
| One Way | Hillsong UNITED |
| Nothing Is Impossible | Planetshakers |
| Trading My Sorrows | Darrell Evans |
| Blessed Be Your Name | Matt Redman |
| Still | Hillsong Worship |
| The Power of Your Love | Geoff Bullock |
| Here I Am to Worship | Tim Hughes |
| The Heart of Worship | Matt Redman |
| Above All | Michael W. Smith |
| I Give You My Heart | Hillsong Worship |
| Mighty to Save | Hillsong Worship |
| Shout to the Lord | Darlene Zschech |
| You Are My All in All | Dennis Jernigan |
| How Great Is Our God | Chris Tomlin |
| Tribes | Victory Worship |
| Lilim (In Your Shelter) | Victory Worship |
| Tagumpay | Victory Worship |

Every Nation Music lists [Tribes](https://www.everynationmusic.org/tribes/), Lilim and Tagumpay in the [Victory Worship catalog](https://www.everynationmusic.org/artists/victory-worship/). Victory Worship also lists [charts and multitracks for Lilim](https://victoryworship.ph/lilim-in-your-shelter/). These references identify source candidates. Treat “Lilim” in the optional list as the same request unless the client wants a distinct recording.

## Optional

| Song | Performer |
| --- | --- |
| Tell the World | Hillsong UNITED |
| Take It All | Hillsong UNITED |
| King of Majesty | Hillsong UNITED |
| One Desire | Hillsong |
| Free | Hillsong UNITED |
| Your Name High | Hillsong UNITED |
| From the Inside Out | Hillsong UNITED |
| Consuming Fire | Hillsong UNITED |
| I'm Not Ashamed | Planetshakers |
| Always | Kristian Stanfill |
| Made to Worship | Chris Tomlin |
| Open the Eyes of My Heart | Paul Baloche |
| Hosanna | Hillsong UNITED |
| Paghilom | Victory Worship |
| Tahan Na | Victory Worship |
| Sa'Yo Lamang | Victory Worship |
| Sapat | Victory Worship |
| Dakilang Katapatan | Papuri |

This list tracks client requests. Verify catalog matches and recording assets before marking songs ready.


## Processing and publication status

The saved catalog already contains “Hosanna”; the remaining 34 requests have all been processed locally into full-length instrumentals and observed pitch maps. All 17 priority titles have complete packages. The publisher validates 33 packages. “Tell the World” remains blocked because its contour is sparse and has long unobserved gaps, even after a lower-confidence retry.

The user confirmed rights clearance and explicitly authorized processing and publication for this batch. Production publication did not occur: this environment has no Cloudinary credentials or Firebase application-default credentials. The 33 publisher-ready packages and the one held package are recorded in the intake tracker and local batch audit.

Lyrics are retrieved at runtime through LRCLIB and are not bundled with the media. The current lookup found 21 synchronized results, 3 plain-lyrics-only results, and 10 recordings without a duration-matched result. All generated pitch maps are observed vocal contours, not expert-verified lead-melody transcriptions.

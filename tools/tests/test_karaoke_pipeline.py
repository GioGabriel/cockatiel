import json
from pathlib import Path

import pytest

from ..karaoke_pipeline import (
  ManifestError,
  SongSpec,
  _ensure_reusable_directory,
  load_manifest_data,
  process_song,
  sanitize_pitch_points,
  summarize_pitch_points,
)


def _song(**overrides: object) -> dict[str, object]:
  song = {
    "drill_id": "gospel_breathe_hillsong_kids",
    "title": "Breathe",
    "artist": "Hillsong Kids",
    "catalog_code": "12179",
    "catalog_volume": "59",
    "source_url": "https://www.youtube.com/watch?v=Rh8fDZhIqyc",
    "rights_confirmed": True,
  }
  song.update(overrides)
  return song


def test_song_spec_preserves_safe_defaults_for_optional_catalog_fields() -> None:
  spec = SongSpec(
    drill_id="gospel_breathe_hillsong_kids",
    title="Breathe",
    artist="Hillsong Kids",
    catalog_code="12179",
    catalog_volume="59",
    source_url="https://www.youtube.com/watch?v=Rh8fDZhIqyc",
    rights_confirmed=True,
    source_status="candidate_official_upload",
    analysis_min_hz=65.0,
    analysis_max_hz=1046.5,
  )

  assert spec.style_category == "Gospel"
  assert spec.difficulty is None
  assert spec.tempo_bpm is None
  assert spec.objective == "Follow the backing track and use the observed vocal contour as a pitch guide."
  assert spec.performance_tips == (
    "Keep the jaw relaxed and sing at a comfortable volume.",
    "Use the pitch guide as a reference; pause if a note feels strained.",
    "The pitch contour is observed from the recording, so treat it as practice guidance.",
  )


def test_manifest_requires_unique_ids_and_https_youtube_sources() -> None:
  manifest = {"schema_version": 1, "rights_confirmed": True, "songs": [_song()]}

  specs = load_manifest_data(manifest)

  assert len(specs) == 1
  assert specs[0].drill_id == "gospel_breathe_hillsong_kids"
  assert specs[0].source_url.endswith("Rh8fDZhIqyc")

  with pytest.raises(ManifestError, match="duplicate drill_id"):
    load_manifest_data({**manifest, "songs": [_song(), _song(title="Other")]})

  with pytest.raises(ManifestError, match="HTTPS YouTube URL"):
    load_manifest_data({**manifest, "songs": [_song(source_url="http://example.com/audio")]})

  with pytest.raises(ManifestError, match="video ID"):
    load_manifest_data(
      {
        **manifest,
        "songs": [_song(source_url="https://www.youtube.com/watch?list=playlist")],
      }
    )


def test_manifest_rejects_unconfirmed_rights_for_processing() -> None:
  with pytest.raises(ManifestError, match="rights_confirmed"):
    load_manifest_data(
      {
        "schema_version": 1,
        "rights_confirmed": False,
        "songs": [_song(rights_confirmed=False)],
      }
    )


def test_manifest_allows_unresolved_entries_without_a_source() -> None:
  specs = load_manifest_data(
    {
      "schema_version": 1,
      "rights_confirmed": True,
      "songs": [_song(source_url=None, source_status="needs_source")],
    }
  )

  assert specs[0].source_url is None
  assert specs[0].source_status == "needs_source"


def test_manifest_preserves_and_validates_source_review_metadata() -> None:
  review = {
    "recording_title": "One Way (Live)",
    "channel": "Hillsong UNITED",
    "duration_sec": 247,
    "reviewed_on": "2026-11-30",
  }
  manifest = {
    "schema_version": 1,
    "rights_confirmed": True,
    "songs": [_song(source_status="verified_official_recording", source_review=review)],
  }

  spec = load_manifest_data(manifest)[0]

  assert spec.source_review == review
  with pytest.raises(ManifestError, match="source_review must be an object"):
    load_manifest_data(
      {
        **manifest,
        "songs": [_song(source_status="verified_official_recording", source_review="unverified")],
      }
    )


def test_manifest_preserves_and_validates_catalog_enrichment() -> None:
  spec = load_manifest_data(
    {
      "schema_version": 1,
      "rights_confirmed": True,
      "songs": [
        _song(
          style_category="Gospel",
          difficulty="beginner",
          tempo_bpm=92,
          objective="Practice the melody with relaxed breath.",
          performance_tips=["Keep the jaw relaxed."],
        )
      ],
    }
  )[0]

  assert spec.style_category == "Gospel"
  assert spec.difficulty == "beginner"
  assert spec.tempo_bpm == 92
  assert spec.objective == "Practice the melody with relaxed breath."
  assert spec.performance_tips == ("Keep the jaw relaxed.",)

  for invalid in ["novice", "", 3]:
    with pytest.raises(ManifestError, match="difficulty"):
      load_manifest_data(
        {
          "schema_version": 1,
          "rights_confirmed": True,
          "songs": [_song(difficulty=invalid)],
        }
      )
  with pytest.raises(ManifestError, match="tempo_bpm"):
    load_manifest_data(
      {
        "schema_version": 1,
        "rights_confirmed": True,
        "songs": [_song(tempo_bpm=400)],
      }
    )


def test_process_song_writes_source_review_into_asset_metadata(monkeypatch, tmp_path) -> None:
  review = {
    "recording_title": "One Way (Live)",
    "channel": "Hillsong UNITED",
    "duration_sec": 247,
    "reviewed_on": "2026-11-30",
  }
  spec = load_manifest_data(
    {
      "schema_version": 1,
      "rights_confirmed": True,
      "songs": [_song(source_status="verified_official_recording", source_review=review)],
    }
  )[0]

  def fake_run(command):
    if command[0] == "yt-dlp":
      output = Path(command[command.index("--output") + 1].replace("%(ext)s", "wav"))
      output.parent.mkdir(parents=True, exist_ok=True)
      output.write_bytes(b"source")
    elif command[0] == "demucs":
      output = Path(command[command.index("-o") + 1]) / "htdemucs" / "source"
      output.mkdir(parents=True, exist_ok=True)
      (output / "vocals.wav").write_bytes(b"vocals")
      (output / "no_vocals.wav").write_bytes(b"instrumental")
    elif command[0] == "ffmpeg":
      Path(command[-1]).write_bytes(b"mp3")

  def fake_pitch_map(_vocal_path, output_path, **_kwargs):
    output_path.write_text('[{"time":0.0,"pitch":220.0}]', encoding="utf-8")
    return {
      "point_count": 1,
      "audio_duration_sec": 247.0,
      "coverage_ratio": 1.0,
      "min_pitch_hz": 220.0,
      "max_pitch_hz": 220.0,
      "pitch_map_kind": "observed_vocal_contour",
    }

  monkeypatch.setattr("tools.karaoke_pipeline._run", fake_run)
  monkeypatch.setattr("tools.karaoke_pipeline.generate_pitch_map", fake_pitch_map)
  monkeypatch.setattr("tools.karaoke_pipeline.estimate_tempo_bpm", lambda _path: 92)
  monkeypatch.setattr("tools.karaoke_pipeline.probe_audio_duration_sec", lambda _path: 247.0)

  process_song(spec, tmp_path, pitch_confidence_floor=0.62)

  metadata = json.loads((tmp_path / spec.drill_id / "metadata.json").read_text(encoding="utf-8"))
  assert metadata["source_status"] == "verified_official_recording"
  assert metadata["source_review"] == review
  assert metadata["tempo_bpm"] == 92
  assert metadata["pitch_confidence_floor"] == 0.62
  assert metadata["difficulty"] == "beginner"
  assert metadata["style_category"] == "Gospel"
  assert metadata["pitch_analysis"]["audio_duration_sec"] == 247.0
  assert not (tmp_path / ".work" / spec.drill_id).exists()


def test_pitch_points_drop_invalid_values_and_low_confidence() -> None:
  points = sanitize_pitch_points(
    [
      {"time": 0.0, "pitch": 220.0, "confidence": 0.95},
      {"time": 0.1, "pitch": 0.0, "confidence": 0.99},
      {"time": 0.2, "pitch": 440.0, "confidence": 0.40},
      {"time": 0.3, "pitch": 9999.0, "confidence": 0.99},
      {"time": 0.4, "pitch": 246.94, "confidence": 0.90},
      {"time": 0.4, "pitch": 246.94, "confidence": 0.90},
    ],
    min_frequency_hz=65.0,
    max_frequency_hz=1046.5,
    min_confidence=0.75,
  )

  assert points == [
    {"time": 0.0, "pitch": 220.0, "confidence": 0.95},
    {"time": 0.4, "pitch": 246.94, "confidence": 0.9},
  ]


def test_pitch_summary_reports_usable_evidence_without_calling_it_a_key_map() -> None:
  points = [
    {"time": 0.0, "pitch": 220.0, "confidence": 0.95},
    {"time": 0.5, "pitch": 246.94, "confidence": 0.90},
  ]

  summary = summarize_pitch_points(points, audio_duration_sec=2.0)

  assert summary["point_count"] == 2
  assert summary["coverage_ratio"] == 0.25
  assert summary["min_pitch_hz"] == 220.0
  assert summary["max_pitch_hz"] == 246.94
  assert summary["pitch_map_kind"] == "observed_vocal_contour"


def test_empty_staging_directory_can_be_reused_after_a_failed_attempt(tmp_path) -> None:
  staging = tmp_path / "staging"
  staging.mkdir()

  _ensure_reusable_directory(staging)

  assert staging.is_dir()


def test_nonempty_staging_directory_is_never_overwritten(tmp_path) -> None:
  staging = tmp_path / "staging"
  staging.mkdir()
  (staging / "partial.download").write_bytes(b"partial")

  with pytest.raises(FileExistsError, match="contains files"):
    _ensure_reusable_directory(staging)


def test_requested_gospel_catalog_entries_match_the_supplied_list() -> None:
  repo_root = Path(__file__).resolve().parents[2]
  manifest = json.loads((repo_root / "scratch/karaoke_gospel_manifest.json").read_text(encoding="utf-8"))
  specs = load_manifest_data(manifest)
  by_id = {spec.drill_id: spec for spec in specs}
  expected = {
    "gospel_glorify_your_name_hillsong_australia": ("Glorify Your Name", "Hillsong Worship", "12347"),
    "gospel_glory_hillsong_australia": ("Glory", "Hillsong Worship", "12350"),
    "gospel_all_for_love_hillsong_united": ("All For Love", "Hillsong UNITED", "18682"),
    "gospel_hosanna_hillsong_united": ("Hosanna", "Hillsong UNITED", "27059"),
    "gospel_lead_me_to_the_cross_hillsong_united": ("Lead Me to the Cross", "Hillsong UNITED", "27121"),
    "gospel_oceans_hillsong_united": ("Oceans (Where Feet May Fail)", "Hillsong UNITED", "16223"),
  }

  assert manifest["rights_confirmed"] is True
  assert set(expected).issubset(by_id)
  for drill_id, (title, artist, catalog_code) in expected.items():
    spec = by_id[drill_id]
    assert (spec.title, spec.artist, spec.catalog_code) == (title, artist, catalog_code)
    assert spec.rights_confirmed is True
    assert spec.source_url is not None


def test_requested_song_batch_preserves_all_unmatched_titles_and_priority_order() -> None:
  repo_root = Path(__file__).resolve().parents[2]
  batch = json.loads((repo_root / "scratch/karaoke_requested_song_batch_2026-11-30.json").read_text(encoding="utf-8"))
  requested = [(song["title"], song["requested_artist"], song["priority"]) for song in batch["songs"]]
  expected = [
    ("One Way", "Hillsong UNITED", "priority"),
    ("Nothing Is Impossible", "Planetshakers", "priority"),
    ("Trading My Sorrows", "Darrell Evans", "priority"),
    ("Blessed Be Your Name", "Matt Redman", "priority"),
    ("Still", "Hillsong Worship", "priority"),
    ("The Power of Your Love", "Geoff Bullock", "priority"),
    ("Here I Am to Worship", "Tim Hughes", "priority"),
    ("The Heart of Worship", "Matt Redman", "priority"),
    ("Above All", "Michael W. Smith", "priority"),
    ("I Give You My Heart", "Hillsong Worship", "priority"),
    ("Mighty to Save", "Hillsong Worship", "priority"),
    ("Shout to the Lord", "Darlene Zschech", "priority"),
    ("You Are My All in All", "Dennis Jernigan", "priority"),
    ("How Great Is Our God", "Chris Tomlin", "priority"),
    ("Tribes", "Victory Worship", "priority"),
    ("Lilim (In Your Shelter)", "Victory Worship", "priority"),
    ("Tagumpay", "Victory Worship", "priority"),
    ("Tell the World", "Hillsong UNITED", "optional"),
    ("Take It All", "Hillsong UNITED", "optional"),
    ("King of Majesty", "Hillsong UNITED", "optional"),
    ("One Desire", "Hillsong", "optional"),
    ("Free", "Hillsong UNITED", "optional"),
    ("Your Name High", "Hillsong UNITED", "optional"),
    ("From the Inside Out", "Hillsong UNITED", "optional"),
    ("Consuming Fire", "Hillsong UNITED", "optional"),
    ("I'm Not Ashamed", "Planetshakers", "optional"),
    ("Always", "Kristian Stanfill", "optional"),
    ("Made to Worship", "Chris Tomlin", "optional"),
    ("Open the Eyes of My Heart", "Paul Baloche", "optional"),
    ("Paghilom", "Victory Worship", "optional"),
    ("Tahan Na", "Victory Worship", "optional"),
    ("Sa'Yo Lamang", "Victory Worship", "optional"),
    ("Sapat", "Victory Worship", "optional"),
    ("Dakilang Katapatan", "Papuri", "optional"),
  ]

  assert batch["rights_confirmed"] is True
  assert batch["authorization"]["status"] == "confirmed"
  assert requested == expected
  assert all(song["source_url"] and song["rights_confirmed"] for song in batch["songs"])


@pytest.mark.parametrize(
  "drill_id,artist,video_id",
  [
    ("gospel_jesus_generation_hillsong_australia", "Hillsong UNITED", "urrrRyBG5l0"),
    ("gospel_a_broken_spirit_don_harris_martin_j", "Martin J. Nystrom", "zSUaenj8_r0"),
    ("gospel_a_heart_like_mine_bryan_duncan", "Bryan Duncan", "oDjxd3yh6OQ"),
    ("gospel_a_man_after_your_own_heart_wayne_kirkpatrick", "Gary Chapman", "cSjv1DJtLDE"),
    ("gospel_a_place_at_your_altar_gerrit_gustafson", "Randy Rothwell", "zs_b7ckCbFE"),
    ("gospel_a_pure_heart_rusty_nelson", "Rusty Nelson", "rrNwrs7pGZc"),
  ],
)
def test_new_recordings_attribute_performers_and_retain_source_evidence(drill_id, artist, video_id) -> None:
  repo_root = Path(__file__).resolve().parents[2]
  manifest = json.loads((repo_root / "scratch/karaoke_gospel_manifest.json").read_text(encoding="utf-8"))
  specs = {spec.drill_id: spec for spec in load_manifest_data(manifest)}
  raw = next(song for song in manifest["songs"] if song["drill_id"] == drill_id)

  assert specs[drill_id].artist == artist
  assert specs[drill_id].source_url == f"https://www.youtube.com/watch?v={video_id}"
  assert specs[drill_id].source_status == "verified_official_recording"
  assert raw["source_review"]["recording_title"]
  assert raw["source_review"]["album"]
  assert 10 <= raw["source_review"]["duration_sec"] <= 600
  assert raw["source_review"]["reviewed_on"] == "2026-11-15"

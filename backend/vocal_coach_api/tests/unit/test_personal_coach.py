import pytest
from pydantic import ValidationError

from app.ai_engine.orchestrator.personal_coach import CoachAnswer, CoachQuestion, PracticePlan


def test_question_limits_input():
  with pytest.raises(ValidationError):
    CoachQuestion(question=" " * 5)
  with pytest.raises(ValidationError):
    CoachQuestion(question="x" * 501)
  assert CoachQuestion(question=" Why did my pitch drift? ").question == "Why did my pitch drift?"


def test_answer_rejects_unmeasured_references():
  answer = CoachAnswer(answer="Try the note gently.", segment_ids=["invented"])
  with pytest.raises(ValueError, match="Unknown"):
    answer.validate_references({"song_section_0_15000"})


def test_plan_requires_catalog_steps_and_history_references():
  plan = PracticePlan(
    focus="Steady pitch", steps=[{"exercise_id": "pitch", "instruction": "Practice quietly.", "session_refs": ["take_1"]}]
  )
  plan.validate_references({"pitch"}, {"take_1"})
  with pytest.raises(ValueError, match="Unknown"):
    plan.validate_references({"breath"}, {"take_1"})
  with pytest.raises(ValueError, match="Unknown"):
    plan.validate_references({"pitch"}, {"take_2"})


def test_plan_uses_only_completed_measured_takes_and_requires_two():
  from types import SimpleNamespace

  from app.ai_engine.orchestrator.personal_coach import recent_take_evidence

  feedback = SimpleNamespace(score_breakdown={
    "score_status": "measured",
    "metric_scores": {"pitch_accuracy": 70},
    "metric_details": {"pitch_accuracy": {"status": "measured"}},
  })
  rows = [
    {"session_id": "a", "status": "processing", "feedback": feedback},
    {"session_id": "b", "status": "completed", "feedback": feedback},
    {"session_id": "c", "status": "completed", "feedback": feedback},
  ]
  assert [row["id"] for row in recent_take_evidence(rows)] == ["b", "c"]


def test_provider_output_is_validated_before_delivery(monkeypatch):
  from types import SimpleNamespace

  from app.ai_engine.orchestrator import personal_coach
  from app.core.exceptions import ApiError

  monkeypatch.setattr(personal_coach, "settings", SimpleNamespace(
    google_ai_enabled=True, google_api_keys=["test-only"], google_ai_model="test-model",
    google_ai_fallback_models=[], google_ai_timeout_s=2, google_ai_max_total_time_s=5,
  ))

  class Provider:
    model = "test-model"

    def __init__(self, **kwargs):
      assert kwargs["api_keys"] == ["test-only"]

    def generate_json(self, *, system_prompt, user_prompt):
      assert "measured evidence" in system_prompt
      assert "section" in user_prompt
      return {"answer": "Try the section again.", "segment_ids": ["unknown"]}, 12

  monkeypatch.setattr(personal_coach, "GoogleAiStudioClient", Provider)
  with pytest.raises(ApiError) as error:
    personal_coach.generate(
      user_id="provider-validation-test", response_type=CoachAnswer, data={"segment": "section"},
      validate=lambda answer: answer.validate_references({"section"}),
    )
  assert error.value.status_code == 503

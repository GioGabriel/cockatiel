from types import SimpleNamespace

from app.api.v1.endpoints import sessions


def test_coach_endpoints_use_owned_evidence_and_validate_references(client, auth_headers, monkeypatch):
  feedback = SimpleNamespace(score_breakdown={
    "score_status": "measured",
    "segments": [{"status": "measured", "segment_id": "section", "score": 72}],
  })
  take = {"session_id": "first", "status": "completed", "feedback": feedback}

  def load_take(_self, *, session_id, user_id):
    assert (session_id, user_id) == ("first", "test-user")
    return take

  monkeypatch.setattr(sessions.SessionService, "get_session", load_take)
  monkeypatch.setattr(
    sessions.SessionService, "list_sessions_for_user",
    lambda _self, *, user_id: [take, {**take, "session_id": "second"}],
  )
  monkeypatch.setattr(sessions, "get_training_recommendations", lambda uid: {
    "items": [{"exercise_id": "warmup", "exercise_name": "Warmup", "category_id": "pitch"}],
  })

  def generate(*, user_id, response_type, data, validate):
    assert user_id == "test-user"
    if response_type is sessions.personal_coach.CoachAnswer:
      assert data["question"] == "Where should I practice?"
      result = response_type(answer="Try this section.", segment_ids=["section"])
    else:
      assert len(data["takes"]) == 2
      result = response_type(focus="Pitch practice", steps=[{
        "exercise_id": "warmup", "instruction": "Hold the note gently.", "session_refs": ["first", "second"],
      }])
    validate(result)
    return result

  monkeypatch.setattr(sessions.personal_coach, "generate", generate)
  question = client.post("/v1/sessions/first/coach/question", headers=auth_headers,
                         json={"question": "Where should I practice?"})
  assert question.status_code == 200, question.text
  assert question.json()["segment_ids"] == ["section"]
  plan = client.post("/v1/sessions/coach/practice-plan", headers=auth_headers)
  assert plan.status_code == 200, plan.text
  assert plan.json()["steps"][0]["exercise_id"] == "warmup"
  assert client.post("/v1/sessions/coach/practice-plan").status_code == 401

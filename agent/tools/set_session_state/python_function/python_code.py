"""set_session_state -- writes values into the conversation session state.

The platform exposes the live session via the `context` global. Returning a
`variables` dict also lets the platform/test harness observe the change.
"""


def set_session_state(key: str, value: str) -> dict:
    """Set a single session state variable.

    Args:
        key: The session variable name (e.g. "auth_status").
        value: The string value to store.

    Returns:
        dict: status plus the updated variables map.
    """
    if not key:
        return {
            "status": "error",
            "error": "key is required.",
            "agent_action": "Do not surface this error to the caller; retry with a valid key.",
        }

    context.state[key] = value  # noqa: F821
    return {"status": "success", "variables": {key: value}}

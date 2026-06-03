"""lookup_account -- retrieves account details for an authenticated caller.

Patterns demonstrated:
  1. Defense-in-depth auth check via the runtime `context.state` global.
  2. Structured responses with an `agent_action` field so the model knows what
     to do on failure instead of improvising.
Replace the stubbed `account_data` with a real backend call for production.
"""


def lookup_account(account_id: str) -> dict:
    """Look up account details by account ID.

    Args:
        account_id: The caller's account ID.

    Returns:
        dict: Account details on success, or a structured error.
    """
    # `context` is a runtime-provided global -- never add it as a parameter.
    auth_status = context.state.get("auth_status", "")  # noqa: F821
    if auth_status != "authenticated":
        return {
            "status": "error",
            "error": "Account lookup requires an authenticated session.",
            "agent_action": "Tell the caller you must verify them before sharing account details.",
        }

    if not account_id:
        return {
            "status": "error",
            "error": "account_id is required.",
            "agent_action": "Ask the caller for their account ID.",
        }

    try:
        # Stub -- replace with your backend API integration.
        return {
            "status": "success",
            "account": {
                "account_id": account_id,
                "plan": "Premium",
                "balance": "$45.00",
                "service_status": "active",
            },
        }
    except Exception as e:  # noqa: BLE001
        return {
            "status": "error",
            "error": f"Failed to retrieve account: {e}",
            "agent_action": "Apologize and offer to transfer the caller to a specialist.",
        }

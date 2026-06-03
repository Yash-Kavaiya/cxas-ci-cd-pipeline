#!/usr/bin/env python3
"""Create or update the voice channel deployment so it serves a given version.

The deploy pipeline first pushes the agent and creates an immutable
``AppVersion``. This script then binds the environment's voice deployment
(Google Telephony Platform / VOICE_ONLY by default) to that version:

  * if the deployment does not exist yet -> create it pointing at the version
  * if it already exists                 -> update it to the new version

This is the "promotion to live traffic" step, done idempotently so the same
pipeline works for the very first deploy and every subsequent one.
"""

import argparse
import sys

from cxas_scrapi import Deployments


def parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--app-name", required=True,
                   help="Full app resource name: projects/.../locations/.../apps/...")
    p.add_argument("--deployment-id", required=True,
                   help="Stable deployment id that serves live traffic (e.g. voice-live).")
    p.add_argument("--version-name", required=True,
                   help="Full AppVersion resource name to promote.")
    p.add_argument("--display-name", default="Voice (Live)",
                   help="Display name used only when creating the deployment.")
    p.add_argument("--channel-type", default="GOOGLE_TELEPHONY_PLATFORM",
                   help="Channel type enum name (e.g. GOOGLE_TELEPHONY_PLATFORM, "
                        "CONTACT_CENTER_AS_A_SERVICE, API, WEB_UI).")
    p.add_argument("--modality", default="VOICE_ONLY",
                   help="Modality enum name (VOICE_ONLY, CHAT_AND_VOICE, CHAT_ONLY).")
    return p.parse_args()


def main() -> int:
    args = parse_args()
    client = Deployments(app_name=args.app_name)

    existing = {
        dep.name.rsplit("/deployments/", 1)[-1]: dep
        for dep in client.list_deployments()
    }

    if args.deployment_id in existing:
        print(f"Updating deployment '{args.deployment_id}' -> {args.version_name}")
        client.update_deployment(
            deployment_id=args.deployment_id,
            app_version=args.version_name,
        )
    else:
        print(
            f"Creating deployment '{args.deployment_id}' "
            f"({args.channel_type}/{args.modality}) -> {args.version_name}"
        )
        client.create_deployment(
            deployment_id=args.deployment_id,
            display_name=args.display_name,
            app_version=args.version_name,
            channel_type=args.channel_type,
            modality=args.modality,
        )

    print("Voice deployment is now serving the promoted version.")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as exc:  # noqa: BLE001
        print(f"ERROR: failed to promote voice deployment: {exc}", file=sys.stderr)
        sys.exit(1)

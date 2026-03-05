import { onCall } from "firebase-functions/v2/https";

/**
 * Internal callable wrapper used by routed collection access functions.
 *
 * Supports:
 * - createInternalCallable(handler)
 * - createInternalCallable(options, handler)
 */
export function createInternalCallable(optionsOrHandler, maybeHandler) {
  const hasOptions =
    typeof optionsOrHandler === "object" &&
    optionsOrHandler !== null &&
    typeof maybeHandler === "function";

  const options = hasOptions ? optionsOrHandler : {};
  const handler = hasOptions ? maybeHandler : optionsOrHandler;

  if (typeof handler !== "function") {
    throw new Error("createInternalCallable requires a handler function");
  }

  return onCall(options, async (request) => handler(request));
}


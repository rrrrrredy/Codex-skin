export class CodexSkinError extends Error {
  constructor(code, message, details = undefined, options = undefined) {
    super(message, options);
    this.name = "CodexSkinError";
    this.code = code;
    if (details !== undefined) this.details = details;
  }
}

export function asCodexSkinError(error, fallbackCode = "E_INTERNAL") {
  if (error instanceof CodexSkinError) return error;
  return new CodexSkinError(
    fallbackCode,
    error instanceof Error ? error.message : String(error),
    undefined,
    error instanceof Error ? { cause: error } : undefined,
  );
}

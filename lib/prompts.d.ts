// Type definitions for prompts module
declare module "../lib/prompts.js" {
  export function getPrompt(promptName: string, variables?: Record<string, any>): string;
  // Add other exports as needed
}

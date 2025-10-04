// Type definitions for agents module
declare module "../../lib/presets/agents.js" {
  export interface AgentPreset {
    id: string;
    name: string;
    // Add other agent preset properties as needed
  }

  export const AGENT_PRESETS: Record<string, AgentPreset>;
  // Add other exports as needed
}

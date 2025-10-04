// Type definitions for the application

declare module "../lib/types/index.js" {
  export interface Agent {
    id: string;
    name: string;
    // Add other agent properties as needed
  }

  export interface Trade {
    id: string;
    // Add trade properties as needed
  }

  // Add other type exports as needed
  export * from './other-types';
}

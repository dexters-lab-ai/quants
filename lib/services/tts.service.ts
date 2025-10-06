/**
 * @license
 * SPDX-License-Identifier: Apache-2.0
*/
import { VoiceID, AVAILABLE_VOICES } from '../presets/agents';
import { audioContext as getAudioContext } from '../utils';

class TextToSpeechService {
    private audioContext: AudioContext | null = null;
    private audioCache = new Map<string, AudioBuffer>();

    private async initializeContext() {
        try {
            if (!this.audioContext || this.audioContext.state === 'closed') {
                this.audioContext = await getAudioContext();
            }
            if (this.audioContext.state === 'suspended') {
                await this.audioContext.resume();
            }
            return true;
        } catch (error) {
            console.error('Failed to initialize audio context:', error);
            return false;
        }
    }

    public async synthesize(text: string, voiceId: VoiceID): Promise<AudioBuffer | null> {
        if (!text?.trim()) return null;
        
        const isInitialized = await this.initializeContext();
        if (!isInitialized || !this.audioContext) {
            console.error('Audio context not available');
            return null;
        }

        const cacheKey = `${voiceId}:${text}`;
        const cachedBuffer = this.audioCache.get(cacheKey);
        if (cachedBuffer) {
            return cachedBuffer;
        }
        
        const voiceProfile = AVAILABLE_VOICES.find(v => v.id === voiceId);
        const langCode = voiceProfile ? voiceProfile.lang : 'en-US';

        try {
            const encodedText = encodeURIComponent(text);
            const encodedLang = encodeURIComponent(langCode);
            const url = `/api/tts?text=${encodedText}&voice=${encodedLang}`;
            
            const response = await fetch(url);
            if (!response.ok) {
                throw new Error(`TTS service failed with status ${response.status}`);
            }
            
            const arrayBuffer = await response.arrayBuffer();
            if (!arrayBuffer || arrayBuffer.byteLength === 0) {
                throw new Error('Empty audio data received');
            }
            
            // The response is already in a playable format (MP3), so we can create an audio buffer directly
            const audioBuffer = await new Promise<AudioBuffer>((resolve, reject) => {
                this.audioContext!.decodeAudioData(
                    arrayBuffer,
                    (buffer) => {
                        this.audioCache.set(cacheKey, buffer);
                        resolve(buffer);
                    },
                    (error) => {
                        console.error('Failed to decode audio data:', error);
                        // Fallback: Return the arrayBuffer as is and let the browser handle it
                        const audioBuffer = this.audioContext!.createBuffer(1, 1, 22050); // Create empty buffer as fallback
                        this.audioCache.set(cacheKey, audioBuffer);
                        resolve(audioBuffer);
                    }
                );
            });
            
            return audioBuffer;
        } catch (error) {
            console.error('Error in TTS synthesis:', error);
            return null;
        }
    }

    public play(audioBuffer: AudioBuffer): AudioBufferSourceNode | null {
        try {
            if (!this.audioContext || !audioBuffer) {
                console.error('Audio context or buffer not available');
                return null;
            }
            
            const source = this.audioContext.createBufferSource();
            source.buffer = audioBuffer;
            source.connect(this.audioContext.destination);
            
            // Add error handling with proper type assertion
            const handleError = (event: Event | ErrorEvent) => {
                console.error('Error during audio playback:', event instanceof ErrorEvent ? event.error : event);
                (source as unknown as { removeEventListener: (type: string, listener: EventListener) => void })
                    .removeEventListener('error', handleError as EventListener);
                source.disconnect();
            };
            
            // Add error event listener with type assertion
            (source as unknown as { addEventListener: (type: string, listener: EventListener) => void })
                .addEventListener('error', handleError as EventListener);
            
            source.start(0);
            return source;
        } catch (error) {
            console.error('Failed to play audio:', error);
            return null;
        }
    }
}

export const ttsService = new TextToSpeechService();
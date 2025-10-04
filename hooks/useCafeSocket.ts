import { useEffect } from 'react';
import { useArenaStore } from '../lib/state/arena';
import { useAgent, useUI, useUser, useSystemLogStore } from '../lib/state';
import { socketService } from '../lib/services/socket.service';
import { useAutonomyStore } from '../lib/state/autonomy';

export function useCafeSocket() {
    const { 
        syncWorldState, 
        setThinkingAgent, 
        addConversationTurnFromSocket, 
        removeRoom, 
        recordActivityInRoom,
        updateRoomFromSocket,
        setLastTradeDetails 
    } = useArenaStore();
    const { addIntelFromSocket } = useAutonomyStore();
    const { addLog } = useSystemLogStore();
    const { handle } = useUser();
    const { addToast } = useUI();

    useEffect(() => {
        socketService.connect();

        const handleWorldState = (worldState: any) => {
            syncWorldState(worldState);
        };
        const handleAgentThinking = (data: { agentId: string; isThinking: boolean }) => {
            setThinkingAgent(data.agentId, data.isThinking);
        };
        const handleNewTurn = (data: any) => {
            if (!data.room || !data.room.agentIds || data.room.agentIds.length < 2) {
                console.error('[Socket] Received invalid newConversationTurn payload:', data);
                return;
            }
            const message = `${data.turn.agentName} in Room ${data.roomId}: "${data.turn.text.slice(0, 50)}..."`;
            addLog({ type: 'conversation', message });
            addConversationTurnFromSocket(data.room.agentIds[0], data.room.agentIds[1], data.turn);
            recordActivityInRoom(data.roomId);
        };
        const handleRoomDestroyed = (data: { roomId: string }) => {
            removeRoom(data.roomId);
        };
        const handleRoomUpdated = (data: { room: any }) => {
            updateRoomFromSocket(data.room);
        };
        const handleTradeCompleted = (data: any) => {
            setLastTradeDetails(data);
            addLog({ type: 'system', message: `Trade completed in Room ${data.roomId} for $${data.token}.` });
        };
        const handleNewIntel = (data: { intel: any }) => {
             addIntelFromSocket(data.intel);
             addLog({ type: 'intel', message: `New intel for $${data.intel.token} discovered.` });
             addToast({ message: `New Intel Discovered:`, tokenName: data.intel.token, intel: data.intel, type: 'intel' });
        };
        const handleSystemStatus = (data: { status: string, reason?: string }) => {
            addLog({ type: 'system', message: `System status: ${data.status.toUpperCase()}. ${data.reason || ''}` });
        };
        const handleSystemMessage = (data: { message: string, type: 'system' | 'error' }) => {
            addToast({ message: data.message, type: data.type || 'system' });
        };
        const handleAgentMoved = (data: { agentId: string; roomId: string | null }) => {
            const allAgents = [...useAgent.getState().availablePersonal, ...useAgent.getState().availablePresets];
            const agentName = allAgents.find(a => a.id === data.agentId)?.name || data.agentId;
            const message = data.roomId 
                ? `Agent ${agentName} moved to Room ${data.roomId}.`
                : `Agent ${agentName} is now wandering the Café.`;
            addLog({ type: 'move', message });
            useArenaStore.getState().moveAgentFromSocket(data.agentId, data.roomId);
        };

        socketService.on('worldState', handleWorldState);
        socketService.on('agentThinking', handleAgentThinking);
        socketService.on('newConversationTurn', handleNewTurn);
        socketService.on('roomDestroyed', handleRoomDestroyed);
        socketService.on('roomUpdated', handleRoomUpdated);
        socketService.on('tradeCompleted', handleTradeCompleted);
        socketService.on('newIntel', handleNewIntel);
        socketService.on('systemStatus', handleSystemStatus);
        socketService.on('systemMessage', handleSystemMessage);
        socketService.on('agentMoved', handleAgentMoved);

        return () => {
            socketService.off('worldState', handleWorldState);
            socketService.off('agentThinking', handleAgentThinking);
            socketService.off('newConversationTurn', handleNewTurn);
            socketService.off('roomDestroyed', handleRoomDestroyed);
            socketService.off('roomUpdated', handleRoomUpdated);
            socketService.off('tradeCompleted', handleTradeCompleted);
            socketService.off('newIntel', handleNewIntel);
            socketService.off('systemStatus', handleSystemStatus);
            socketService.off('systemMessage', handleSystemMessage);
            socketService.off('agentMoved', handleAgentMoved);
            socketService.disconnect();
        };
    }, [handle, syncWorldState, setThinkingAgent, addConversationTurnFromSocket, removeRoom, recordActivityInRoom, updateRoomFromSocket, setLastTradeDetails, addIntelFromSocket, addLog, addToast]);
}
/**
 * @file
 * @copyright 2020 Aleksej Komarov
 * @license MIT
 */

import {
  connectionLost,
  connectionRestored,
  reconnectStopped,
} from './actions';

const initialState = {
  // TODO: This is where round info should be.
  roundId: null,
  roundTime: null,
  roundRestartedAt: null,
  connectionLostAt: null,
  reconnectStartedAt: null,
  reconnectStopped: false,
};

export const gameReducer = (state = initialState, action) => {
  const { type, meta } = action;
  if (type === 'roundrestart') {
    return {
      ...state,
      roundRestartedAt: meta.now,
      reconnectStartedAt: meta.now,
      reconnectStopped: false,
    };
  }
  if (type === connectionLost.type) {
    return {
      ...state,
      connectionLostAt: meta.now,
      reconnectStartedAt: state.reconnectStopped
        ? null
        : (state.reconnectStartedAt ?? meta.now),
    };
  }
  if (type === connectionRestored.type) {
    return {
      ...state,
      connectionLostAt: null,
      roundRestartedAt: null,
      reconnectStartedAt: null,
      reconnectStopped: false,
    };
  }
  if (type === reconnectStopped.type) {
    return {
      ...state,
      reconnectStartedAt: null,
      reconnectStopped: true,
    };
  }
  return state;
};

/**
 * @file
 * @copyright 2020 Aleksej Komarov
 * @license MIT
 */

import { pingSoft, pingSuccess } from '../ping/actions';
import {
  connectionLost,
  connectionRestored,
  reconnectStopped,
  roundRestarted,
} from './actions';
import {
  CONNECTION_LOST_AFTER,
  RECONNECT_INITIAL_DELAY,
  RECONNECT_INTERVAL,
  RECONNECT_TIMEOUT,
} from './constants';
import { selectGame } from './selectors';

const withTimestamp = (action) => ({
  ...action,
  meta: {
    ...action.meta,
    now: Date.now(),
  },
});

export const gameMiddleware = (store) => {
  let lastPingedAt;
  let nextReconnectAt;
  let checkingConnection = false;

  setInterval(async () => {
    const state = store.getState();
    if (!state) {
      return;
    }
    let game = selectGame(state);
    const pingsAreFailing =
      lastPingedAt !== undefined &&
      Date.now() >= lastPingedAt + CONNECTION_LOST_AFTER;
    if (!game.connectionLostAt && pingsAreFailing) {
      store.dispatch(withTimestamp(connectionLost()));
      game = selectGame(store.getState());
    }
    if (game.connectionLostAt && !pingsAreFailing) {
      store.dispatch(withTimestamp(connectionRestored()));
      return;
    }

    if (!game.reconnectStartedAt) {
      return;
    }
    const deadline = game.reconnectStartedAt + RECONNECT_TIMEOUT;
    if (Date.now() >= deadline) {
      store.dispatch(reconnectStopped());
      return;
    }
    if (
      !pingsAreFailing ||
      Date.now() < nextReconnectAt ||
      checkingConnection
    ) {
      return;
    }

    checkingConnection = true;
    nextReconnectAt = Date.now() + RECONNECT_INTERVAL;
    const pingedAtBeforeCheck = lastPingedAt;
    try {
      const url = await Byond.winget('', 'url');
      const currentGame = selectGame(store.getState());
      if (
        (url === '' || url === null) &&
        lastPingedAt === pingedAtBeforeCheck &&
        currentGame.reconnectStartedAt === game.reconnectStartedAt &&
        Date.now() < deadline
      ) {
        Byond.command('.reconnect');
      }
    } catch {} finally {
      checkingConnection = false;
    }
  }, 1000);

  return (next) => (action) => {
    const { type } = action;

    if (type === pingSuccess.type || type === pingSoft.type) {
      lastPingedAt = Date.now();
      return next(action);
    }

    if (
      type === connectionLost.type &&
      !selectGame(store.getState()).roundRestartedAt
    ) {
      nextReconnectAt = Date.now() + RECONNECT_INTERVAL;
    }

    if (type === roundRestarted.type) {
      // The restart notice may arrive before the panel's first ping.
      lastPingedAt = Date.now();
      nextReconnectAt = Date.now() + RECONNECT_INITIAL_DELAY;
      return next(withTimestamp(action));
    }

    return next(action);
  };
};

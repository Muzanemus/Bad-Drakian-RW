import {
  afterEach,
  beforeEach,
  describe,
  expect,
  it,
  mock,
  spyOn,
} from 'bun:test';

import {
  applyMiddleware,
  combineReducers,
  createStore,
} from '../../common/redux';
import { pingSoft } from '../ping/actions';
import { reconnectStopped, roundRestarted } from './actions';
import {
  CONNECTION_LOST_AFTER,
  RECONNECT_INITIAL_DELAY,
  RECONNECT_INTERVAL,
  RECONNECT_TIMEOUT,
} from './constants';
import { gameMiddleware } from './middleware';
import { gameReducer } from './reducer';

describe('automatic reconnects', () => {
  let now;
  let tick;
  let store;
  let command;
  let winget;
  let previousByond;

  beforeEach(() => {
    now = 1000000;
    spyOn(Date, 'now').mockImplementation(() => now);
    spyOn(globalThis, 'setInterval').mockImplementation((callback) => {
      tick = callback;
      return 0;
    });
    previousByond = globalThis.Byond;
    command = mock(() => {});
    winget = mock(async () => '');
    globalThis.Byond = { command, winget };
    store = createStore(
      combineReducers({ game: gameReducer }),
      applyMiddleware(gameMiddleware),
    );
    store.dispatch(pingSoft({ afk: false }));
  });

  afterEach(() => {
    mock.restore();
    globalThis.Byond = previousByond;
  });

  const advance = async (milliseconds) => {
    now += milliseconds;
    await tick();
  };

  it('retries a killed server without a restart notice', async () => {
    await advance(CONNECTION_LOST_AFTER - 1);
    expect(store.getState().game.connectionLostAt).toBeNull();
    await advance(1);
    expect(store.getState().game.connectionLostAt).toBe(now);
    expect(store.getState().game.roundRestartedAt).toBeNull();
    expect(command).not.toHaveBeenCalled();
    await advance(RECONNECT_INTERVAL - 1);
    expect(command).not.toHaveBeenCalled();
    await advance(1);
    expect(winget).toHaveBeenCalledWith('', 'url');
    expect(command).toHaveBeenCalledWith('.reconnect');
    await advance(RECONNECT_INTERVAL);
    expect(command).toHaveBeenCalledTimes(2);
  });

  it('can reconnect when the restart notice arrives before the first ping', async () => {
    store = createStore(
      combineReducers({ game: gameReducer }),
      applyMiddleware(gameMiddleware),
    );
    store.dispatch(roundRestarted());
    await advance(RECONNECT_INITIAL_DELAY);
    expect(command).toHaveBeenCalledWith('.reconnect');
  });

  it('waits a minute, then keeps retrying during a multi-minute outage', async () => {
    store.dispatch(roundRestarted());
    await advance(RECONNECT_INITIAL_DELAY - 1);
    expect(command).not.toHaveBeenCalled();
    await advance(1);
    expect(command).toHaveBeenCalledWith('.reconnect');
    for (let i = 0; i < 12; i++) {
      await advance(RECONNECT_INTERVAL - 1);
      expect(command).toHaveBeenCalledTimes(i + 1);
      await advance(1);
      expect(command).toHaveBeenCalledTimes(i + 2);
    }
  });

  it('does not interrupt a healthy connection while shutdown is pending', async () => {
    store.dispatch(roundRestarted());
    for (let i = 0; i < 10; i++) {
      await advance(RECONNECT_INTERVAL);
      store.dispatch(pingSoft({ afk: true }));
    }
    expect(command).not.toHaveBeenCalled();
  });

  it('stops on restored server messages and clears the restart notice', async () => {
    store.dispatch(roundRestarted());
    await advance(RECONNECT_INITIAL_DELAY);
    expect(command).toHaveBeenCalledTimes(1);
    store.dispatch(pingSoft({ afk: true }));
    await tick();
    expect(store.getState().game.roundRestartedAt).toBeNull();
    expect(store.getState().game.connectionLostAt).toBeNull();
    await advance(RECONNECT_INTERVAL);
    expect(command).toHaveBeenCalledTimes(1);
  });

  it('stops after fifteen minutes and can handle a later restart', async () => {
    store.dispatch(roundRestarted());
    await advance(RECONNECT_INITIAL_DELAY);
    expect(command).toHaveBeenCalledTimes(1);
    await advance(RECONNECT_TIMEOUT - RECONNECT_INITIAL_DELAY);
    await advance(RECONNECT_INTERVAL);
    expect(command).toHaveBeenCalledTimes(1);
    store.dispatch(pingSoft({ afk: false }));
    await tick();
    store.dispatch(roundRestarted());
    await advance(RECONNECT_INITIAL_DELAY);
    expect(command).toHaveBeenCalledTimes(2);
  });

  it('does not retry at or beyond the fifteen-minute deadline', async () => {
    store.dispatch(roundRestarted());
    await advance(RECONNECT_INITIAL_DELAY);
    for (
      let elapsed = RECONNECT_INITIAL_DELAY + RECONNECT_INTERVAL;
      elapsed < RECONNECT_TIMEOUT;
      elapsed += RECONNECT_INTERVAL
    ) {
      await advance(RECONNECT_INTERVAL);
    }
    expect(command).toHaveBeenCalledTimes(56);
    await advance(RECONNECT_INTERVAL);
    await advance(RECONNECT_INTERVAL);
    expect(command).toHaveBeenCalledTimes(56);
  });

  it('leaves a stalled but connected client alone', async () => {
    winget.mockResolvedValue('127.0.0.1:12345');
    await advance(CONNECTION_LOST_AFTER);
    await advance(RECONNECT_INTERVAL);
    await advance(RECONNECT_INTERVAL);
    expect(winget).toHaveBeenCalledTimes(2);
    expect(command).not.toHaveBeenCalled();
    winget.mockResolvedValue(null);
    await advance(RECONNECT_INTERVAL);
    expect(command).toHaveBeenCalledTimes(1);
  });

  it('does not treat regular AFK heartbeats as a disconnect', async () => {
    for (let i = 0; i < 100; i++) {
      await advance(RECONNECT_INTERVAL);
      store.dispatch(pingSoft({ afk: true }));
    }
    expect(store.getState().game.connectionLostAt).toBeNull();
    expect(winget).not.toHaveBeenCalled();
    expect(command).not.toHaveBeenCalled();
  });

  it('stops an unannounced outage at its deadline and handles later outages', async () => {
    await advance(CONNECTION_LOST_AFTER);
    const startedAt = now;
    await advance(RECONNECT_INTERVAL);
    expect(command).toHaveBeenCalledTimes(1);
    await advance(RECONNECT_TIMEOUT - RECONNECT_INTERVAL - 1);
    expect(command).toHaveBeenCalledTimes(2);
    await advance(1);
    expect(now).toBe(startedAt + RECONNECT_TIMEOUT);
    expect(store.getState().game.reconnectStopped).toBe(true);
    await advance(RECONNECT_INTERVAL);
    expect(command).toHaveBeenCalledTimes(2);
    store.dispatch(pingSoft({ afk: false }));
    await tick();
    expect(store.getState().game.reconnectStopped).toBe(false);
    await advance(CONNECTION_LOST_AFTER);
    await advance(RECONNECT_INTERVAL);
    expect(command).toHaveBeenCalledTimes(3);
  });

  it('allows the player to stop retries before or during a disconnect', async () => {
    store.dispatch(roundRestarted());
    store.dispatch(reconnectStopped());
    await advance(RECONNECT_INITIAL_DELAY);
    expect(command).not.toHaveBeenCalled();
    store.dispatch(pingSoft({ afk: false }));
    await tick();
    await advance(CONNECTION_LOST_AFTER);
    await advance(RECONNECT_INTERVAL);
    expect(command).toHaveBeenCalledTimes(1);
    store.dispatch(reconnectStopped());
    await advance(RECONNECT_INTERVAL);
    expect(command).toHaveBeenCalledTimes(1);
  });

  it('waits for a server heartbeat before detecting an unannounced loss', async () => {
    store = createStore(
      combineReducers({ game: gameReducer }),
      applyMiddleware(gameMiddleware),
    );
    await advance(RECONNECT_TIMEOUT);
    expect(store.getState().game.connectionLostAt).toBeNull();
    expect(command).not.toHaveBeenCalled();
  });

  it('ignores a local connection check that completes after a heartbeat', async () => {
    let resolveUrl;
    winget.mockImplementation(
      () =>
        new Promise((resolve) => {
          resolveUrl = resolve;
        }),
    );
    store.dispatch(roundRestarted());
    const pending = advance(RECONNECT_INITIAL_DELAY);
    store.dispatch(pingSoft({ afk: false }));
    resolveUrl('');
    await pending;
    expect(command).not.toHaveBeenCalled();
  });

  it('ignores a local connection check that completes after cancellation', async () => {
    let resolveUrl;
    winget.mockImplementation(
      () =>
        new Promise((resolve) => {
          resolveUrl = resolve;
        }),
    );
    store.dispatch(roundRestarted());
    const pending = advance(RECONNECT_INITIAL_DELAY);
    store.dispatch(reconnectStopped());
    resolveUrl('');
    await pending;
    expect(command).not.toHaveBeenCalled();
  });

  it('ignores a local connection check that completes at the deadline', async () => {
    let resolveUrl;
    winget.mockImplementation(
      () =>
        new Promise((resolve) => {
          resolveUrl = resolve;
        }),
    );
    store.dispatch(roundRestarted());
    const pending = advance(RECONNECT_INITIAL_DELAY);
    now += RECONNECT_TIMEOUT - RECONNECT_INITIAL_DELAY;
    resolveUrl('');
    await pending;
    expect(command).not.toHaveBeenCalled();
  });

  it('keeps only one local connection check in flight', async () => {
    let resolveUrl;
    winget.mockImplementation(
      () =>
        new Promise((resolve) => {
          resolveUrl = resolve;
        }),
    );
    store.dispatch(roundRestarted());
    const pending = advance(RECONNECT_INITIAL_DELAY);
    await advance(RECONNECT_INTERVAL);
    expect(winget).toHaveBeenCalledTimes(1);
    resolveUrl('');
    await pending;
    expect(command).toHaveBeenCalledTimes(1);
  });

  it('recovers from a failed or unavailable local connection check', async () => {
    winget.mockRejectedValueOnce(new Error('connection query failed'));
    store.dispatch(roundRestarted());
    await advance(RECONNECT_INITIAL_DELAY);
    expect(command).not.toHaveBeenCalled();
    winget.mockResolvedValueOnce(undefined);
    await advance(RECONNECT_INTERVAL);
    expect(command).not.toHaveBeenCalled();
    await advance(RECONNECT_INTERVAL);
    expect(command).toHaveBeenCalledTimes(1);
  });
});

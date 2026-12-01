import '@testing-library/jest-dom/vitest';
import { cleanup } from '@testing-library/react';
import { afterEach } from 'vitest';

// Vitest sans « globals » : on retire nous-mêmes le rendu de chaque test.
afterEach(() => cleanup());

// jsdom ne fournit pas ResizeObserver, utilisé par les graphiques Recharts.
globalThis.ResizeObserver ??= class {
  observe() {}
  unobserve() {}
  disconnect() {}
};

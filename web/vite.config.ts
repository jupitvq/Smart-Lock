import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';
import pandacss from '@pandacss/vite';
import tsconfigPaths from 'vite-tsconfig-paths';

export default defineConfig({
  plugins: [pandacss(), tsconfigPaths(), react()],
  server: {
    port: 5173,
    host: true,
  },
});

import { defineConfig } from '@pandacss/dev';
import { amber } from './src/theme/colors/amber';
import { blue } from './src/theme/colors/blue';
import { green } from './src/theme/colors/green';
import { indigo } from './src/theme/colors/indigo';
import { orange } from './src/theme/colors/orange';
import { red } from './src/theme/colors/red';
import { slate } from './src/theme/colors/slate';
import { animationStyles } from './src/theme/animation-styles';
import { conditions } from './src/theme/conditions';
import { globalCss } from './src/theme/global-css';
import { keyframes } from './src/theme/keyframes';
import { layerStyles } from './src/theme/layer-styles';
import { recipes, slotRecipes } from './src/theme/recipes';
import { textStyles } from './src/theme/text-styles';
import { colors } from './src/theme/tokens/colors';
import { durations } from './src/theme/tokens/durations';
import { shadows } from './src/theme/tokens/shadows';
import { zIndex } from './src/theme/tokens/z-index';

export default defineConfig({
  preflight: true,
  presets: ['@pandacss/preset-base', '@pandacss/preset-panda'],
  include: ['./src/**/*.{js,jsx,ts,tsx}'],
  exclude: [],
  jsxFramework: 'react',
  outdir: 'styled-system',
  staticCss: {
    recipes: {
      toast: ['*'],
      datePicker: ['*'],
      skeleton: ['*'],
    },
  },

  plugins: [
    {
      name: 'Remove Panda Preset Colors',
      hooks: {
        'preset:resolved': ({ utils, preset, name }) =>
          name === '@pandacss/preset-panda'
            ? utils.omit(preset, [
                'theme.tokens.colors',
                'theme.semanticTokens.colors',
              ])
            : preset,
      },
    },
  ],

  theme: {
    extend: {
      semanticTokens: {
        radii: {
          l1: { value: '{radii.sm}' },
          l2: { value: '{radii.md}' },
          l3: { value: '{radii.lg}' },
        },
        colors: {
          fg: {
            default: {
              value: {
                _light: '{colors.gray.12}',
                _dark: '{colors.gray.12}',
              },
            },
            muted: {
              value: {
                _light: '{colors.gray.11}',
                _dark: '{colors.gray.11}',
              },
            },
            subtle: {
              value: {
                _light: '{colors.gray.10}',
                _dark: '{colors.gray.10}',
              },
            },
          },
          border: {
            value: {
              _light: '{colors.gray.4}',
              _dark: '{colors.gray.4}',
            },
          },
          error: {
            value: {
              _light: '{colors.red.9}',
              _dark: '{colors.red.9}',
            },
          },
          gray: slate,
          indigo,
          blue,
          green,
          amber,
          orange,
          red,
        },
        shadows,
      },
      animationStyles,
      recipes,
      slotRecipes,
      keyframes,
      layerStyles,
      textStyles,
      tokens: {
        colors,
        durations,
        zIndex,
      },
    },
  },

  globalCss,
  conditions,
});
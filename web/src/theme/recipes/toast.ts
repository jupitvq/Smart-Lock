import { toastAnatomy } from '@ark-ui/react/anatomy'
import { defineSlotRecipe } from '@pandacss/dev'

export const toast = defineSlotRecipe({
  className: 'toast',
  jsx: ['Toaster', 'Toast'],
  slots: toastAnatomy.keys(),
  base: {
    group: {
      zIndex: 'toast',
    },
    root: {
      alignItems: 'start',
      background: 'gray.surface.bg',
      borderWidth: '1px',
      borderColor: 'gray.outline.border',
      borderRadius: 'l3',
      boxShadow: 'lg',
      display: 'flex',
      gap: '3',
      height: 'var(--height)',
      minWidth: { base: 'calc(100vw - 2rem)', sm: '360px' },
      maxWidth: '420px',
      opacity: 'var(--opacity)',
      overflowWrap: 'anywhere',
      p: '4',
      pe: '10',
      position: 'relative',
      scale: 'var(--scale)',
      transitionDuration: 'slow',
      transitionProperty: 'translate, scale, opacity, height',
      transitionTimingFunction: 'default',
      translate: 'var(--x) var(--y)',
      width: 'full',
      willChange: 'translate, opacity, scale',
      zIndex: 'var(--z-index)',
    },
    title: {
      color: 'fg.default',
      fontWeight: 'semibold',
      textStyle: 'sm',
    },
    description: {
      color: 'fg.muted',
      textStyle: 'sm',
    },
    actionTrigger: {
      color: 'colorPalette.plain.fg',
      cursor: 'pointer',
      fontWeight: 'semibold',
      textStyle: 'sm',
    },
    closeTrigger: {
      position: 'absolute',
      top: '2',
      insetEnd: '2',
    },
  },
})

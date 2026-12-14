import { datePickerAnatomy } from '@ark-ui/react/anatomy'
import { defineSlotRecipe } from '@pandacss/dev'

export const datePicker = defineSlotRecipe({
  className: 'date-picker',
  slots: datePickerAnatomy.keys(),
  base: {
    root: {
      display: 'flex',
      flexDirection: 'column',
      gap: '1.5',
    },
    positioner: {
      zIndex: 'popover',
    },
    content: {
      background: 'gray.surface.bg',
      borderWidth: '1px',
      borderColor: 'border',
      borderRadius: 'l3',
      boxShadow: 'lg',
      display: 'flex',
      flexDirection: 'column',
      gap: '3',
      p: '4',
      width: '332px',
      maxWidth: 'calc(100vw - 2rem)',
      zIndex: 'popover',
      _open: {
        animationName: 'fade-in',
        animationDuration: 'fast',
      },
      _closed: {
        animationName: 'fade-out',
        animationDuration: 'faster',
      },
      _hidden: {
        display: 'none',
      },
    },
    control: {
      display: 'flex',
      flexDirection: 'row',
      alignItems: 'center',
      gap: '1.5',
    },
    label: {
      color: 'fg.default',
      fontWeight: 'medium',
      textStyle: 'xs',
    },
    tableHeader: {
      color: 'fg.muted',
      fontWeight: 'semibold',
      height: '8',
      textStyle: 'xs',
      textAlign: 'center',
    },
    viewControl: {
      display: 'flex',
      alignItems: 'center',
      gap: '2',
      justifyContent: 'space-between',
    },
    rangeText: {
      fontWeight: 'semibold',
      textStyle: 'sm',
      color: 'fg.default',
    },
    table: {
      width: 'full',
      borderCollapse: 'separate',
      borderSpacing: '1',
      m: '-1',
    },
    tableCell: {
      textAlign: 'center',
    },
    tableCellTrigger: {
      width: '100%',
      height: '9',
      minWidth: '9',
      display: 'inline-flex',
      alignItems: 'center',
      justifyContent: 'center',
      position: 'relative',
      borderRadius: 'l2',
      textStyle: 'sm',
      fontWeight: 'medium',
      color: 'fg.default',
      cursor: 'pointer',
      transitionProperty: 'background, color, border-color',
      transitionDuration: 'fast',
      _hover: {
        background: 'gray.subtle.bg.hover',
      },
      _today: {
        fontWeight: 'bold',
        color: 'indigo.11',
        _after: {
          content: '""',
          position: 'absolute',
          bottom: '1',
          width: '1',
          height: '1',
          borderRadius: 'full',
          background: 'indigo.solid.bg',
        },
      },
      '&[data-in-range]': {
        background: 'indigo.subtle.bg',
        color: 'indigo.11',
      },
      _selected: {
        background: 'indigo.solid.bg',
        color: 'indigo.solid.fg',
        _hover: {
          background: 'indigo.solid.bg.hover',
        },
        _after: {
          background: 'indigo.solid.fg',
        },
      },
      '&[data-outside-range]': {
        color: 'fg.subtle',
        opacity: 0.45,
      },
      _disabled: {
        opacity: 0.35,
        cursor: 'not-allowed',
      },
    },
    view: {
      display: 'flex',
      flexDirection: 'column',
      gap: '3',
      _hidden: {
        display: 'none',
      },
    },
  },
})

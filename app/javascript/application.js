// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
import "@hotwired/turbo-rails"
import "controllers"
import * as bootstrap from "bootstrap"

// Debug what's available in bootstrap
console.log('Bootstrap object:', bootstrap)
console.log('Available keys:', Object.keys(bootstrap))

// Initialize Bootstrap tooltips
function initializeTooltips() {
  console.log('Initializing tooltips...')
  const tooltipTriggerList = document.querySelectorAll('[data-bs-toggle="tooltip"]')
  console.log('Found tooltip elements:', tooltipTriggerList.length)
  
  // Try different ways to access Tooltip
  if (bootstrap.Tooltip) {
    console.log('Found bootstrap.Tooltip')
    const tooltipList = [...tooltipTriggerList].map((tooltipTriggerEl) => {
      // Avoid duplicate instances when turbo:load and DOMContentLoaded both run, or on revisits.
      if (typeof bootstrap.Tooltip.getOrCreateInstance === 'function') {
        return bootstrap.Tooltip.getOrCreateInstance(tooltipTriggerEl)
      }
      if (bootstrap.Tooltip.getInstance(tooltipTriggerEl)) {
        return bootstrap.Tooltip.getInstance(tooltipTriggerEl)
      }
      return new bootstrap.Tooltip(tooltipTriggerEl)
    })
    console.log('Initialized tooltips:', tooltipList.length)
  } else if (window.bootstrap && window.bootstrap.Tooltip) {
    console.log('Found window.bootstrap.Tooltip')
    const Tooltip = window.bootstrap.Tooltip
    const tooltipList = [...tooltipTriggerList].map((tooltipTriggerEl) => {
      if (typeof Tooltip.getOrCreateInstance === 'function') {
        return Tooltip.getOrCreateInstance(tooltipTriggerEl)
      }
      if (Tooltip.getInstance(tooltipTriggerEl)) {
        return Tooltip.getInstance(tooltipTriggerEl)
      }
      return new Tooltip(tooltipTriggerEl)
    })
    console.log('Initialized tooltips:', tooltipList.length)
  } else {
    console.log('Tooltip not found in bootstrap object')
  }
}

// Initialize Bootstrap popovers
function initializePopovers() {
  console.log('Initializing popovers...')
  const popoverTriggerList = document.querySelectorAll('[data-bs-toggle="popover"]')
  console.log('Found popover elements:', popoverTriggerList.length)
  
  if (bootstrap.Popover) {
    console.log('Found bootstrap.Popover')
    const popoverList = [...popoverTriggerList].map((popoverTriggerEl) => {
      if (bootstrap.Popover.getInstance(popoverTriggerEl)) {
        return bootstrap.Popover.getInstance(popoverTriggerEl)
      }
      return new bootstrap.Popover(popoverTriggerEl, {
        html: true,
        sanitize: false
      })
    })
    console.log('Initialized popovers:', popoverList.length)
  } else if (window.bootstrap && window.bootstrap.Popover) {
    console.log('Found window.bootstrap.Popover')
    const popoverList = [...popoverTriggerList].map((popoverTriggerEl) => {
      if (window.bootstrap.Popover.getInstance(popoverTriggerEl)) {
        return window.bootstrap.Popover.getInstance(popoverTriggerEl)
      }
      return new window.bootstrap.Popover(popoverTriggerEl, {
        html: true,
        sanitize: false
      })
    })
    console.log('Initialized popovers:', popoverList.length)
  } else {
    console.log('Popover not found in bootstrap object')
  }
  
  // Hover/focus popovers that coexist with collapse toggles (about-me status + compact clarity react)
  const statusPopoverList = document.querySelectorAll('[data-status-popover="true"], [data-hover-popover="true"]')
  console.log('Found status popover elements:', statusPopoverList.length)
  
  // Helper function to decode HTML entities
  function decodeHtmlEntities(html) {
    const textarea = document.createElement('textarea')
    textarea.innerHTML = html
    return textarea.value
  }
  
  if (bootstrap.Popover) {
    const statusPopoverInstances = [...statusPopoverList].map(popoverEl => {
      const escapedContent = popoverEl.getAttribute('data-bs-content')
      const content = escapedContent ? decodeHtmlEntities(escapedContent) : ''
      const trigger = popoverEl.getAttribute('data-bs-trigger') || 'hover'
      const placement = popoverEl.getAttribute('data-bs-placement') || 'top'
      
      return new bootstrap.Popover(popoverEl, {
        html: true,
        sanitize: false,
        trigger: trigger,
        placement: placement,
        content: content
      })
    })
    console.log('Initialized status popovers:', statusPopoverInstances.length)
  } else if (window.bootstrap && window.bootstrap.Popover) {
    const statusPopoverInstances = [...statusPopoverList].map(popoverEl => {
      const escapedContent = popoverEl.getAttribute('data-bs-content')
      const content = escapedContent ? decodeHtmlEntities(escapedContent) : ''
      const trigger = popoverEl.getAttribute('data-bs-trigger') || 'hover'
      const placement = popoverEl.getAttribute('data-bs-placement') || 'top'
      
      return new window.bootstrap.Popover(popoverEl, {
        html: true,
        sanitize: false,
        trigger: trigger,
        placement: placement,
        content: content
      })
    })
    console.log('Initialized status popovers:', statusPopoverInstances.length)
  }
}

// Initialize Bootstrap toasts (skip ones already shown so turbo:render is safe)
function initializeToasts() {
  const toastElList = document.querySelectorAll('.toast:not([data-toast-initialized])')
  if (toastElList.length === 0) return

  const ToastCtor = (typeof bootstrap !== 'undefined' && bootstrap.Toast)
    ? bootstrap.Toast
    : (window.bootstrap && window.bootstrap.Toast)

  if (!ToastCtor) return

  ;[...toastElList].forEach(toastEl => {
    toastEl.setAttribute('data-toast-initialized', 'true')
    const toast = new ToastCtor(toastEl, {
      autohide: true,
      delay: Number(toastEl.dataset.bsDelay) || 5000
    })
    toast.show()
  })
}

// Energy total calculation functionality
function updateEnergyTotal() {
  console.log('ENERGY_UPDATE:: 1. Updating energy total...');
  // const inputs = document.querySelectorAll('input[name*="[anticipated_energy_percentage]"]')
  const inputs = document.querySelectorAll('[name^="tenure_"][name$="_anticipated_energy"]');

  console.log('ENERGY_UPDATE:: Found energy inputs:', inputs.length);
  
  const total = Array.from(inputs).reduce((sum, input) => {
    const value = parseFloat(input.value) || 0;
    console.log('ENERGY_UPDATE:: 2. Input value:', input.value, 'Parsed:', value);
    return sum + value;
  }, 0)
  
  console.log('ENERGY_UPDATE:: 3. Total energy calculated:', total);
  
  // Update all energy total displays
  document.querySelectorAll('.energy-total-display').forEach(display => {
    console.log('ENERGY_UPDATE:: 4. Updating energy total display:', display);
    display.textContent = `${Math.round(total)}%`
  })
  
  // Update alert classes on energy total containers
  document.querySelectorAll('.energy-total').forEach(container => {
    console.log('ENERGY_UPDATE:: 5. Updating energy total container classes:', container);
    
    // Remove all alert classes
    container.classList.remove('alert-info', 'alert-warning', 'alert-danger', 'alert-success');
    
    // Add appropriate class based on total
    if (total === 0) {
      container.classList.add('alert-info');
      console.log('ENERGY_UPDATE:: 6. Added alert-info class');
    } else if (total === 100) {
      container.classList.add('alert-success');
      console.log('ENERGY_UPDATE:: 7. Added alert-success class');
    } else if (total > 100) {
      container.classList.add('alert-danger');
      console.log('ENERGY_UPDATE:: 8. Added alert-danger class');
    } else if (total < 100) {
      container.classList.add('alert-warning');
      console.log('ENERGY_UPDATE:: 9. Added alert-warning class');
    }
  })
}

// Initialize share huddle functionality
function initializeShareHuddle() {
  console.log('Initializing share huddle functionality...')
  const shareButtons = document.querySelectorAll('.share-huddle-btn')
  console.log('Found share buttons:', shareButtons.length)
  
  shareButtons.forEach(button => {
    button.addEventListener('click', async (e) => {
      e.preventDefault()
      e.stopPropagation()
      
      const joinUrl = button.dataset.joinUrl
      const linkType = button.dataset.type || 'join'
      console.log('Copying URL to clipboard:', joinUrl)
      
      try {
        await navigator.clipboard.writeText(joinUrl)
        console.log('URL copied to clipboard successfully')
        
        // Show success feedback
        const originalIcon = button.innerHTML
        button.innerHTML = '<i class="bi bi-check"></i>'
        button.classList.remove('text-muted')
        button.classList.add('text-success')
        
        // Reset after 2 seconds
        setTimeout(() => {
          if (linkType === 'join') {
            button.innerHTML = '<i class="bi bi-people me-2"></i>Share Join Link'
          } else {
            button.innerHTML = '<i class="bi bi-star me-2"></i>Share Feedback Link'
          }
          button.classList.remove('text-success')
          button.classList.add('text-muted')
        }, 2000)
        
        // Show toast notification
        const message = linkType === 'join' ? 'Join link copied to clipboard!' : 'Feedback link copied to clipboard!'
        showToast(message, 'success')
      } catch (err) {
        console.error('Failed to copy URL to clipboard:', err)
        
        // Fallback for older browsers
        const textArea = document.createElement('textarea')
        textArea.value = joinUrl
        document.body.appendChild(textArea)
        textArea.select()
        document.execCommand('copy')
        document.body.removeChild(textArea)
        
        // Show success feedback
        const originalIcon = button.innerHTML
        button.innerHTML = '<i class="bi bi-check"></i>'
        button.classList.remove('text-muted')
        button.classList.add('text-success')
        
        setTimeout(() => {
          button.innerHTML = '<i class="bi bi-link-45deg"></i>'
          button.classList.remove('text-success')
          button.classList.add('text-muted')
        }, 2000)
        
        showToast('Huddle link copied to clipboard!', 'success')
      }
    })
  })
}

// Show toast notification
function showToast(message, type = 'info') {
  const toastContainer = document.getElementById('toast-container') || createToastContainer()
  
  const toastHtml = `
    <div class="toast" role="alert" aria-live="assertive" aria-atomic="true">
      <div class="toast-header">
        <strong class="me-auto">${type === 'success' ? 'Success' : 'Info'}</strong>
        <button type="button" class="btn-close" data-bs-dismiss="toast" aria-label="Close"></button>
      </div>
      <div class="toast-body">
        ${message}
      </div>
    </div>
  `
  
  toastContainer.insertAdjacentHTML('beforeend', toastHtml)
  
  const toastElement = toastContainer.lastElementChild
  const toast = new bootstrap.Toast(toastElement, {
    autohide: true,
    delay: 3000
  })
  toast.show()
  
  // Remove toast element after it's hidden
  toastElement.addEventListener('hidden.bs.toast', () => {
    toastElement.remove()
  })
}

// Create toast container if it doesn't exist
function createToastContainer() {
  const container = document.createElement('div')
  container.id = 'toast-container'
  container.className = 'toast-container position-fixed top-0 end-0 p-3'
  container.style.zIndex = '1055'
  document.body.appendChild(container)
  return container
}


function initializeEnergyUpdateListening() {
  // Find all selects that match your naming convention
  const energySelects = document.querySelectorAll('[name^="tenure_"][name$="_anticipated_energy"]');
  console.log('ENERGY_UPDATE:: LISTENING COUNT:', energySelects.length);

  // Attach a change listener to each one
  energySelects.forEach((el) => {
    console.log('ENERGY_UPDATE:: LISTENING FOR CHANGE ON:', el.name);
    el.addEventListener('change', (e) => {
      console.log('Changed:', e.target.name, 'Value:', e.target.value);
      updateEnergyTotal();
    });
  });
}

// Apply filter for a specific toggle
function applyAuditToggleFilter(toggle) {
  const section = toggle.dataset.section
  const snapshotId = toggle.dataset.snapshotId
  const showOnlyChanges = toggle.checked
  
  // Find all tbody elements for this section
  const tbodySelectors = []
  
  if (section === 'employment') {
    tbodySelectors.push(`#audit_${snapshotId}_employment`)
  } else {
    // For assignments, abilities, and aspirations, find all tbody elements
    // that start with the section prefix
    const allTbodies = document.querySelectorAll(`tbody[id^="audit_${snapshotId}_${section}_"]`)
    allTbodies.forEach(tbody => {
      tbodySelectors.push(`#${tbody.id}`)
    })
  }
  
  // Toggle visibility of rows
  tbodySelectors.forEach(selector => {
    const tbody = document.querySelector(selector)
    if (tbody) {
      const rows = tbody.querySelectorAll('tr.audit_value_row')
      rows.forEach(row => {
        if (showOnlyChanges) {
          // Hide rows with no difference
          if (row.classList.contains('audit_value_row_no_diff')) {
            row.style.display = 'none'
          } else {
            row.style.display = ''
          }
        } else {
          // Show all rows
          row.style.display = ''
        }
      })
    }
  })
}

// Initialize audit trail toggle functionality (using event delegation)
// This only needs to be set up once since it uses event delegation
let auditToggleInitialized = false

function initializeAuditToggle() {
  if (auditToggleInitialized) return
  auditToggleInitialized = true
  
  // Use event delegation to handle dynamically added toggles
  document.addEventListener('change', function(e) {
    if (e.target.classList.contains('audit-show-changes-toggle')) {
      applyAuditToggleFilter(e.target)
    }
  })
  
  // Apply filter when collapse sections are shown (Bootstrap collapse event)
  document.addEventListener('shown.bs.collapse', function(e) {
    // Find all checked toggles within the collapsed section that was just shown
    const collapseElement = e.target
    const checkedToggles = collapseElement.querySelectorAll('.audit-show-changes-toggle:checked')
    checkedToggles.forEach(toggle => {
      applyAuditToggleFilter(toggle)
    })
  })
  
  // Apply filter for all checked toggles on page load (for visible sections)
  const checkedToggles = document.querySelectorAll('.audit-show-changes-toggle:checked')
  checkedToggles.forEach(toggle => {
    applyAuditToggleFilter(toggle)
  })
}

// Initialize collapse summary visibility toggle
function initializeCollapseSummaries() {
  // Handle collapse show/hide events to toggle summary visibility
  document.addEventListener('shown.bs.collapse', function(e) {
    const collapseElement = e.target
    // Find the summary element for this collapse (previous sibling with .collapse-summary class)
    const summaryElement = collapseElement.previousElementSibling
    if (summaryElement && summaryElement.classList.contains('collapse-summary')) {
      summaryElement.classList.add('hidden')
    }
  })
  
  document.addEventListener('hidden.bs.collapse', function(e) {
    const collapseElement = e.target
    // Find the summary element for this collapse (previous sibling with .collapse-summary class)
    const summaryElement = collapseElement.previousElementSibling
    if (summaryElement && summaryElement.classList.contains('collapse-summary')) {
      summaryElement.classList.remove('hidden')
    }
  })
  
  // Initialize visibility on page load - hide summaries for any expanded collapses
  document.querySelectorAll('.collapse.show').forEach(collapseElement => {
    const summaryElement = collapseElement.previousElementSibling
    if (summaryElement && summaryElement.classList.contains('collapse-summary')) {
      summaryElement.classList.add('hidden')
    }
  })
}

let spotlightFooterPopoversWindowBound = false

function placeSpotlightFooterPopover(popover) {
  const trigger = document.querySelector(`[popovertarget="${CSS.escape(popover.id)}"]`)
  if (!trigger) return

  const pad = 8
  const gap = 4
  popover.style.position = 'fixed'
  popover.style.inset = 'auto'
  popover.style.margin = '0'
  popover.style.right = 'auto'
  popover.style.bottom = 'auto'

  const triggerRect = trigger.getBoundingClientRect()
  const width = Math.min(popover.offsetWidth, window.innerWidth - pad * 2)
  const height = popover.offsetHeight
  const menuEnd = popover.dataset.menuEnd !== 'false'

  let left = menuEnd ? triggerRect.right - width : triggerRect.left
  left = Math.min(Math.max(pad, left), window.innerWidth - width - pad)

  let top = triggerRect.bottom + gap
  if (top + height > window.innerHeight - pad) {
    const above = triggerRect.top - height - gap
    top = above >= pad ? above : Math.max(pad, window.innerHeight - height - pad)
  }

  popover.style.left = `${Math.round(left)}px`
  popover.style.top = `${Math.round(top)}px`
}

function openSpotlightFooterPopovers() {
  return Array.from(document.querySelectorAll('.spotlight-footer-popover')).filter((popover) => {
    if (typeof popover.matches === 'function') {
      try {
        return popover.matches(':popover-open')
      } catch (_error) {
        return popover.classList.contains('is-open')
      }
    }
    return popover.classList.contains('is-open')
  })
}

function initializeSpotlightFooterPopovers() {
  document.querySelectorAll('.spotlight-footer-popover').forEach((popover) => {
    if (popover.dataset.footerPopoverBound === 'true') return
    popover.dataset.footerPopoverBound = 'true'

    if ('popover' in HTMLElement.prototype) {
      popover.addEventListener('toggle', (event) => {
        if (event.newState === 'open') {
          requestAnimationFrame(() => placeSpotlightFooterPopover(popover))
        }
      })
      return
    }

    const trigger = document.querySelector(`[popovertarget="${CSS.escape(popover.id)}"]`)
    if (!trigger) return
    popover.classList.remove('is-open')
    trigger.addEventListener('click', (event) => {
      event.preventDefault()
      const willOpen = !popover.classList.contains('is-open')
      document.querySelectorAll('.spotlight-footer-popover.is-open').forEach((openPopover) => {
        openPopover.classList.remove('is-open')
      })
      if (willOpen) {
        popover.classList.add('is-open')
        placeSpotlightFooterPopover(popover)
      }
    })
  })

  if (spotlightFooterPopoversWindowBound) return
  spotlightFooterPopoversWindowBound = true
  const repositionOpen = () => openSpotlightFooterPopovers().forEach(placeSpotlightFooterPopover)
  window.addEventListener('resize', repositionOpen)
  window.addEventListener('scroll', repositionOpen, true)
}

// Try multiple events to ensure tooltips and toasts are initialized
document.addEventListener('turbo:load', () => {
  initializeTooltips()
  initializePopovers()
  initializeSpotlightFooterPopovers()
  initializeToasts()
  initializeShareHuddle()
  updateEnergyTotal()
  initializeEnergyUpdateListening()
  initializeAuditToggle()
  initializeCollapseSummaries()
})
// 422 form re-renders use turbo:render (not always turbo:load) — show flash toasts
document.addEventListener('turbo:render', () => {
  initializeToasts()
})
document.addEventListener('turbo:frame-load', () => {
  initializeTooltips()
  initializePopovers()
  initializeSpotlightFooterPopovers()
})
document.addEventListener('DOMContentLoaded', () => {
  initializeTooltips()
  initializePopovers()
  initializeSpotlightFooterPopovers()
  initializeToasts()
  initializeShareHuddle()
  updateEnergyTotal()
  initializeEnergyUpdateListening()
  initializeAuditToggle()
  initializeCollapseSummaries()
})

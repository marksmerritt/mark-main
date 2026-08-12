export function csrfToken() {
  return document.querySelector("meta[name='csrf-token']")?.content
}

// POST a JSON body and return the parsed response.
export async function postJson(url, body, token = csrfToken()) {
  const response = await fetch(url, {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      "X-CSRF-Token": token
    },
    body: JSON.stringify(body)
  })
  return await response.json()
}

// POST a JSON body and reload the page when the server reports success.
// `successKey` is the response key the endpoint sets (e.g. "updated").
export async function postJsonAndReload(url, body, { successKey, errorMessage, token = csrfToken() }) {
  try {
    const result = await postJson(url, body, token)
    if (result[successKey] !== undefined) {
      window.location.reload()
    } else {
      alert(result.error || errorMessage)
    }
  } catch {
    alert(errorMessage)
  }
}

// Submit a form as multipart data, following any redirect the server returns.
export async function submitForm(form, { onSuccess, reload = false } = {}) {
  const response = await fetch(form.action, {
    method: "POST",
    body: new FormData(form),
    headers: {
      "X-CSRF-Token": csrfToken(),
      "Accept": "text/html"
    }
  })

  if (response.redirected) {
    window.Turbo.visit(response.url)
    return
  }

  if (onSuccess) onSuccess()
  if (reload) window.Turbo.visit(window.location.href)
}

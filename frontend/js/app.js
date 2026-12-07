/* ==========================================================================
   University Student Management System — Tier 1 application logic
   Vanilla JavaScript (no framework, no build step).

   Responsibilities:
     - Backend health check (badge in the header)
     - CRUD calls to the Flask REST API
     - Specialty filtering (server-side) + search (client-side)
     - Inline validation, loading states, accessible toast feedback
   ========================================================================== */
(function () {
  "use strict";

  // -------------------------------------------------------------------------
  // Configuration & constants
  // -------------------------------------------------------------------------
  var config = window.APP_CONFIG || {};
  var API_BASE_URL = String(config.API_BASE_URL || "").replace(/\/+$/, "");

  var DEFAULT_SPECIALTIES = [
    "Cloud Computing",
    "Data Security",
    "Software Engineering",
    "Networks & Telecom",
  ];

  // Mirrors the VARCHAR limits enforced by the backend and the database.
  var FIELD_RULES = {
    registration_number: { label: "Le numéro d'inscription", max: 50 },
    last_name: { label: "Le nom", max: 100 },
    first_name: { label: "Le prénom", max: 100 },
    specialty: { label: "La spécialité", max: 100 },
  };

  var HEALTH_INTERVAL_MS = 30000;
  var SEARCH_DEBOUNCE_MS = 200;
  var TOAST_DURATION_MS = 4500;

  // -------------------------------------------------------------------------
  // Application state
  // -------------------------------------------------------------------------
  var state = {
    students: [],          // rows returned by GET /api/students
    knownSpecialties: [],  // rows returned by GET /api/specialties
    editingId: null,       // null = create mode, number = edit mode
    loadError: false,
    healthChecked: false,
    healthTimer: null,
    searchTimer: null,
  };

  // DOM references, populated by cacheDom()
  var dom = {};

  // -------------------------------------------------------------------------
  // API layer — every network call goes through this single helper
  // -------------------------------------------------------------------------
  function apiRequest(path, options) {
    if (!API_BASE_URL) {
      return Promise.reject(
        new Error("API_BASE_URL manquant : configurez frontend/js/config.js.")
      );
    }

    var requestOptions = Object.assign({ method: "GET" }, options || {});
    requestOptions.headers = Object.assign(
      { Accept: "application/json" },
      requestOptions.body ? { "Content-Type": "application/json" } : {},
      requestOptions.headers || {}
    );

    return fetch(API_BASE_URL + path, requestOptions)
      .catch(function (networkError) {
        console.error("Network error:", networkError);
        throw new Error(
          "Impossible de joindre le serveur. Vérifiez que le backend est démarré."
        );
      })
      .then(function (response) {
        return response.text().then(function (rawBody) {
          var payload = null;
          if (rawBody) {
            try {
              payload = JSON.parse(rawBody);
            } catch (parseError) {
              payload = null;
            }
          }

          if (!response.ok) {
            var message =
              payload && payload.error
                ? payload.error
                : "Erreur serveur (" + response.status + ").";
            throw new Error(message);
          }
          return payload;
        });
      });
  }

  // -------------------------------------------------------------------------
  // Health check
  // -------------------------------------------------------------------------
  function setHealthBadge(status) {
    var variants = {
      online: { text: "Connected", className: "status-badge status-badge--online" },
      offline: { text: "Disconnected", className: "status-badge status-badge--offline" },
      checking: { text: "Checking…", className: "status-badge status-badge--checking" },
    };
    var variant = variants[status] || variants.checking;
    dom.healthBadge.className = variant.className;
    dom.healthText.textContent = variant.text;
  }

  function checkHealth() {
    if (document.hidden) {
      return; // Do not poll the API from a background tab.
    }

    // Show "Checking…" only on the very first call, not on every poll.
    if (!state.healthChecked) {
      setHealthBadge("checking");
    }

    return apiRequest("/health")
      .then(function (result) {
        var connected = result && result.database === "connected";
        setHealthBadge(connected ? "online" : "offline");
      })
      .catch(function (error) {
        console.warn("Health check failed:", error.message);
        setHealthBadge("offline");
      })
      .finally(function () {
        state.healthChecked = true;
      });
  }

  // -------------------------------------------------------------------------
  // Students: read + filter
  // -------------------------------------------------------------------------
  function loadStudents() {
    var specialty = dom.specialtyFilter.value;
    state.loadError = false;
    dom.tableBody.setAttribute("aria-busy", "true");
    renderLoadingRow();

    var query = specialty ? "?specialty=" + encodeURIComponent(specialty) : "";

    return apiRequest("/students" + query)
      .then(function (students) {
        state.students = Array.isArray(students) ? students : [];
        renderStudents();
        mergeSpecialtyOptions();
      })
      .catch(function (error) {
        state.students = [];
        state.loadError = true;
        renderStudents();
        showToast(error.message, "error");
      })
      .finally(function () {
        dom.tableBody.setAttribute("aria-busy", "false");
      });
  }

  function loadSpecialties() {
    return apiRequest("/specialties")
      .then(function (specialties) {
        state.knownSpecialties = Array.isArray(specialties) ? specialties : [];
      })
      .catch(function (error) {
        // Non-critical: the static specialty list still works.
        console.warn("Could not load specialties:", error.message);
      })
      .finally(function () {
        mergeSpecialtyOptions();
      });
  }

  // -------------------------------------------------------------------------
  // Students: render table
  // -------------------------------------------------------------------------
  function getVisibleStudents() {
    var term = dom.searchInput.value.trim().toLowerCase();
    if (!term) {
      return state.students;
    }
    return state.students.filter(function (student) {
      return [
        student.registration_number,
        student.last_name,
        student.first_name,
        student.specialty,
      ].some(function (value) {
        return String(value || "").toLowerCase().indexOf(term) !== -1;
      });
    });
  }

  function renderStudents() {
    var students = getVisibleStudents();
    dom.tableBody.replaceChildren();

    if (state.loadError) {
      dom.tableBody.appendChild(
        buildMessageRow(
          "Impossible de charger les étudiants.",
          "Vérifiez que le backend et la base de données sont démarrés."
        )
      );
    } else if (students.length === 0) {
      var filtered =
        dom.specialtyFilter.value !== "" || dom.searchInput.value.trim() !== "";
      dom.tableBody.appendChild(
        buildMessageRow(
          filtered
            ? "Aucun étudiant ne correspond aux filtres."
            : "Aucun étudiant enregistré.",
          filtered
            ? "Essayez une autre spécialité ou modifiez votre recherche."
            : "Cliquez sur « + Ajouter un étudiant » pour créer la première fiche."
        )
      );
    } else {
      students.forEach(function (student) {
        dom.tableBody.appendChild(buildStudentRow(student));
      });
    }

    var total = state.students.length;
    var shown = students.length;

    if (state.loadError || total === 0) {
      dom.resultCount.textContent = "";
    } else if (shown === total) {
      dom.resultCount.textContent = total + (total > 1 ? " étudiants" : " étudiant");
    } else {
      dom.resultCount.textContent = shown + " sur " + total + " étudiants";
    }
  }

  function renderLoadingRow() {
    dom.tableBody.replaceChildren();
    var row = document.createElement("tr");
    var cell = document.createElement("td");
    cell.colSpan = 5;
    cell.className = "table-message";
    cell.textContent = "Chargement des étudiants…";
    row.appendChild(cell);
    dom.tableBody.appendChild(row);
  }

  function buildMessageRow(title, hint) {
    var row = document.createElement("tr");
    var cell = document.createElement("td");
    cell.colSpan = 5;
    cell.className = "table-message";

    var wrapper = document.createElement("div");
    wrapper.className = "empty-state";

    var strong = document.createElement("strong");
    strong.textContent = title;

    var span = document.createElement("span");
    span.textContent = hint;

    wrapper.appendChild(strong);
    wrapper.appendChild(span);
    cell.appendChild(wrapper);
    row.appendChild(cell);
    return row;
  }

  function buildStudentRow(student) {
    var row = document.createElement("tr");

    row.appendChild(textCell(student.registration_number, "cell-mono"));
    row.appendChild(textCell(student.last_name));
    row.appendChild(textCell(student.first_name));

    var specialtyCell = document.createElement("td");
    var badge = document.createElement("span");
    badge.className = "badge";
    badge.textContent = student.specialty;
    specialtyCell.appendChild(badge);
    row.appendChild(specialtyCell);

    var actionsCell = document.createElement("td");
    var actions = document.createElement("div");
    actions.className = "cell-actions";
    actions.appendChild(
      actionButton(
        "edit",
        "Modifier",
        student.id,
        "btn--warning",
        "Modifier " + student.first_name + " " + student.last_name
      )
    );
    actions.appendChild(
      actionButton(
        "delete",
        "Supprimer",
        student.id,
        "btn--danger",
        "Supprimer " + student.first_name + " " + student.last_name
      )
    );
    actionsCell.appendChild(actions);
    row.appendChild(actionsCell);

    return row;
  }

  function textCell(value, className) {
    var cell = document.createElement("td");
    cell.textContent = value == null ? "" : String(value);
    if (className) {
      cell.className = className;
    }
    return cell;
  }

  function actionButton(action, label, id, modifier, ariaLabel) {
    var button = document.createElement("button");
    button.type = "button";
    button.className = "btn btn--sm " + modifier;
    button.dataset.action = action;
    button.dataset.id = String(id);
    button.setAttribute("aria-label", ariaLabel);
    button.textContent = label;
    return button;
  }

  // -------------------------------------------------------------------------
  // Specialty filter + datalist (static defaults + dynamic values)
  // -------------------------------------------------------------------------
  function mergeSpecialtyOptions() {
    var values = new Set(DEFAULT_SPECIALTIES);

    state.knownSpecialties.forEach(function (value) {
      if (value) {
        values.add(value);
      }
    });
    state.students.forEach(function (student) {
      if (student.specialty) {
        values.add(student.specialty);
      }
    });

    var currentFilter = dom.specialtyFilter.value;
    // Keep a selected value visible even if the last matching row was deleted.
    if (currentFilter && !values.has(currentFilter)) {
      values.add(currentFilter);
    }

    var sorted = Array.from(values).sort();

    dom.specialtyFilter.replaceChildren();

    var allOption = document.createElement("option");
    allOption.value = "";
    allOption.textContent = "Toutes les spécialités";
    dom.specialtyFilter.appendChild(allOption);

    sorted.forEach(function (value) {
      var option = document.createElement("option");
      option.value = value;
      option.textContent = value;
      dom.specialtyFilter.appendChild(option);
    });

    dom.specialtyFilter.value = values.has(currentFilter) ? currentFilter : "";

    dom.specialtyOptions.replaceChildren();
    sorted.forEach(function (value) {
      var option = document.createElement("option");
      option.value = value;
      dom.specialtyOptions.appendChild(option);
    });
  }

  // -------------------------------------------------------------------------
  // Form: open / close / validate / submit
  // -------------------------------------------------------------------------
  function openForm(student) {
    resetForm();

    if (student) {
      state.editingId = student.id;
      dom.fields.registration_number.value = student.registration_number;
      dom.fields.last_name.value = student.last_name;
      dom.fields.first_name.value = student.first_name;
      dom.fields.specialty.value = student.specialty;
      dom.formTitle.textContent = "Modifier l'étudiant";
      dom.submitBtn.textContent = "Enregistrer les modifications";
    }

    dom.formCard.hidden = false;
    dom.formCard.classList.add("is-open");

    var reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    dom.formCard.scrollIntoView({
      behavior: reduceMotion ? "auto" : "smooth",
      block: "start",
    });

    window.setTimeout(function () {
      if (!dom.formCard.hidden) {
        dom.fields.registration_number.focus({ preventScroll: true });
      }
    }, 150);
  }

  function closeForm() {
    var hadFocus = dom.formCard.contains(document.activeElement);

    dom.formCard.hidden = true;
    dom.formCard.classList.remove("is-open");
    resetForm();

    if (hadFocus) {
      dom.addBtn.focus({ preventScroll: true });
    }
  }

  function resetForm() {
    state.editingId = null;
    dom.form.reset();
    clearFieldErrors();
    dom.formTitle.textContent = "Ajouter un étudiant";
    dom.submitBtn.textContent = "Ajouter l'étudiant";
  }

  function setFieldError(fieldName, message) {
    var input = dom.fields[fieldName];
    var errorElement = dom.fieldErrors[fieldName];

    if (message) {
      input.classList.add("is-invalid");
      input.setAttribute("aria-invalid", "true");
      errorElement.textContent = message;
    } else {
      input.classList.remove("is-invalid");
      input.removeAttribute("aria-invalid");
      errorElement.textContent = "";
    }
  }

  function clearFieldErrors() {
    Object.keys(dom.fields).forEach(function (name) {
      setFieldError(name, "");
    });
  }

  function validateForm() {
    clearFieldErrors();

    var values = {};
    var firstInvalid = null;

    Object.keys(FIELD_RULES).forEach(function (name) {
      var rule = FIELD_RULES[name];
      var input = dom.fields[name];
      var value = input.value.trim();
      values[name] = value;

      var message = "";
      if (!value) {
        message = rule.label + " est obligatoire.";
      } else if (value.length > rule.max) {
        message = rule.label + " ne doit pas dépasser " + rule.max + " caractères.";
      }

      if (message) {
        setFieldError(name, message);
        if (!firstInvalid) {
          firstInvalid = input;
        }
      }
    });

    if (firstInvalid) {
      firstInvalid.focus();
      return null;
    }
    return values;
  }

  function setFormBusy(isBusy, label) {
    dom.submitBtn.disabled = isBusy;
    dom.form.setAttribute("aria-busy", String(isBusy));
    if (label) {
      dom.submitBtn.textContent = label;
    }
  }

  function handleSubmit(event) {
    event.preventDefault();

    var values = validateForm();
    if (!values) {
      showToast("Veuillez corriger les champs indiqués.", "error");
      return;
    }

    var editingId = state.editingId;
    var originalLabel = dom.submitBtn.textContent;

    setFormBusy(true, editingId ? "Enregistrement…" : "Ajout…");

    var request = editingId
      ? apiRequest("/students/" + editingId, {
          method: "PUT",
          body: JSON.stringify(values),
        })
      : apiRequest("/students", {
          method: "POST",
          body: JSON.stringify(values),
        });

    request
      .then(function () {
        showToast(
          editingId
            ? "Étudiant modifié avec succès."
            : "Étudiant ajouté avec succès.",
          "success"
        );
        closeForm();
        checkHealth();
        return Promise.all([loadStudents(), loadSpecialties()]);
      })
      .catch(function (error) {
        showToast(error.message, "error");
        dom.submitBtn.textContent = originalLabel;
      })
      .finally(function () {
        setFormBusy(false);
      });
  }

  // -------------------------------------------------------------------------
  // Students: delete
  // -------------------------------------------------------------------------
  function deleteStudent(id) {
    var student = state.students.find(function (item) {
      return item.id === id;
    });
    if (!student) {
      return;
    }

    var confirmed = window.confirm(
      "Supprimer définitivement l'étudiant " +
        student.first_name +
        " " +
        student.last_name +
        " ?"
    );
    if (!confirmed) {
      return;
    }

    apiRequest("/students/" + id, { method: "DELETE" })
      .then(function () {
        showToast("Étudiant supprimé avec succès.", "success");
        if (state.editingId === id) {
          closeForm();
        }
        return Promise.all([loadStudents(), loadSpecialties()]);
      })
      .catch(function (error) {
        showToast(error.message, "error");
      });
  }

  // -------------------------------------------------------------------------
  // Toast feedback (auto-dismiss, screen-reader friendly, manual close)
  // -------------------------------------------------------------------------
  function showToast(message, type) {
    var isError = type === "error";

    var toast = document.createElement("div");
    toast.className = "toast toast--" + (isError ? "error" : "success");
    toast.setAttribute("role", isError ? "alert" : "status");

    var text = document.createElement("p");
    text.className = "toast-message";
    text.textContent = message;

    var closeButton = document.createElement("button");
    closeButton.type = "button";
    closeButton.className = "toast-close";
    closeButton.setAttribute("aria-label", "Fermer la notification");
    closeButton.textContent = "×";

    toast.appendChild(text);
    toast.appendChild(closeButton);
    dom.toastContainer.appendChild(toast);

    var timer = window.setTimeout(function () {
      removeToast(toast);
    }, TOAST_DURATION_MS);

    closeButton.addEventListener("click", function () {
      window.clearTimeout(timer);
      removeToast(toast);
    });
  }

  function removeToast(toast) {
    toast.classList.add("is-leaving");
    window.setTimeout(function () {
      if (toast.parentNode) {
        toast.parentNode.removeChild(toast);
      }
    }, 180);
  }

  // -------------------------------------------------------------------------
  // DOM wiring
  // -------------------------------------------------------------------------
  function cacheDom() {
    dom.healthBadge = document.getElementById("health-badge");
    dom.healthText = document.getElementById("health-text");
    dom.specialtyFilter = document.getElementById("specialty-filter");
    dom.searchInput = document.getElementById("search-input");
    dom.addBtn = document.getElementById("add-btn");
    dom.formCard = document.getElementById("form-card");
    dom.form = document.getElementById("student-form");
    dom.formTitle = document.getElementById("form-title");
    dom.submitBtn = document.getElementById("submit-btn");
    dom.cancelBtn = document.getElementById("cancel-btn");
    dom.resultCount = document.getElementById("result-count");
    dom.tableBody = document.getElementById("students-tbody");
    dom.toastContainer = document.getElementById("toast-container");
    dom.specialtyOptions = document.getElementById("specialty-options");

    dom.fields = {
      registration_number: document.getElementById("registration_number"),
      last_name: document.getElementById("last_name"),
      first_name: document.getElementById("first_name"),
      specialty: document.getElementById("specialty"),
    };

    dom.fieldErrors = {
      registration_number: document.getElementById("registration_number-error"),
      last_name: document.getElementById("last_name-error"),
      first_name: document.getElementById("first_name-error"),
      specialty: document.getElementById("specialty-error"),
    };
  }

  function bindEvents() {
    dom.addBtn.addEventListener("click", function () {
      openForm(null);
    });

    dom.cancelBtn.addEventListener("click", closeForm);
    dom.form.addEventListener("submit", handleSubmit);

    // Specialty filter => server-side query (?specialty=...)
    dom.specialtyFilter.addEventListener("change", loadStudents);

    // Search => client-side filtering with a small debounce
    dom.searchInput.addEventListener("input", function () {
      window.clearTimeout(state.searchTimer);
      state.searchTimer = window.setTimeout(renderStudents, SEARCH_DEBOUNCE_MS);
    });

    // Table actions (event delegation for dynamically created rows)
    dom.tableBody.addEventListener("click", function (event) {
      var button = event.target.closest("button[data-action]");
      if (!button) {
        return;
      }

      var id = Number(button.dataset.id);
      if (button.dataset.action === "edit") {
        var student = state.students.find(function (item) {
          return item.id === id;
        });
        if (student) {
          openForm(student);
        }
      } else if (button.dataset.action === "delete") {
        deleteStudent(id);
      }
    });

    // Clear a field's error as soon as the user edits it.
    Object.keys(dom.fields).forEach(function (name) {
      dom.fields[name].addEventListener("input", function () {
        setFieldError(name, "");
      });
    });

    // Escape closes the form without saving.
    document.addEventListener("keydown", function (event) {
      if (event.key === "Escape" && !dom.formCard.hidden) {
        closeForm();
      }
    });
  }

  function init() {
    cacheDom();
    bindEvents();

    mergeSpecialtyOptions();
    checkHealth();
    loadStudents();
    loadSpecialties();

    state.healthTimer = window.setInterval(checkHealth, HEALTH_INTERVAL_MS);
  }

  document.addEventListener("DOMContentLoaded", init);
})();

package sa.natbokh.api.settings.model;

/** Published after the settings in use changed (admin save, or a direct database edit). */
public record SettingsChangedEvent(AppSettings before, AppSettings after) {
}

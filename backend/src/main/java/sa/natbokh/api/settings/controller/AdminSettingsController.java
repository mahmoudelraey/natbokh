package sa.natbokh.api.settings.controller;

import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import sa.natbokh.api.common.config.SecurityConfig;
import sa.natbokh.api.settings.dto.SettingsDtos.ProviderRequest;
import sa.natbokh.api.settings.dto.SettingsDtos.SettingsUpdate;
import sa.natbokh.api.settings.dto.SettingsDtos.SettingsView;
import sa.natbokh.api.settings.service.SettingsService;

/** Admin الإعدادات page (admin only, see SecurityConfig). Every change applies at once. */
@RestController
@RequestMapping("/api/v1/admin/settings")
public class AdminSettingsController {

    private final SettingsService settings;

    public AdminSettingsController(SettingsService settings) {
        this.settings = settings;
    }

    @GetMapping
    public SettingsView get() {
        return settings.view();
    }

    @PutMapping
    public SettingsView update(@RequestBody SettingsUpdate req) {
        return settings.update(req);
    }

    @PostMapping("/providers")
    public SettingsView addProvider(@RequestBody ProviderRequest req) {
        return settings.saveProvider(null, req, true);
    }

    @PutMapping("/providers/{id}")
    public SettingsView updateProvider(@PathVariable String id, @RequestBody ProviderRequest req) {
        return settings.saveProvider(id, req, false);
    }

    @DeleteMapping("/providers/{id}")
    public SettingsView deleteProvider(@PathVariable String id) {
        return settings.deleteProvider(id);
    }
}

package sa.natbokh.api.ai.model;

import sa.natbokh.api.ai.provider.AiProvider;
import sa.natbokh.api.suggestion.dto.SuggestionDtos.SuggestionDto;

import java.time.Instant;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.function.Consumer;

/**
 * One "اقتراحات ذكية" request sent to several providers in parallel.
 * Results are added as each provider answers; the app polls {@link #snapshot()}.
 */
public class AiJob {

    public enum Status { PENDING, DONE, FAILED }

    public record ProviderState(String id, String label, Status status, Long ms, String message) {
    }

    public record Item(String provider, String label, SuggestionDto suggestion) {
    }

    public record Snapshot(String id, boolean done, List<ProviderState> providers, List<Item> results) {
    }

    private final String id;
    private final Instant createdAt = Instant.now();
    private final Map<String, ProviderState> providers = new LinkedHashMap<>();
    private final List<Item> results = new ArrayList<>();
    private final Set<String> dishNames = new HashSet<>();
    private Consumer<Snapshot> onDone = s -> { };
    private boolean doneFired;

    public AiJob(String id, List<AiProvider> started) {
        this.id = id;
        for (AiProvider p : started) {
            providers.put(p.id(), new ProviderState(p.id(), p.label(), Status.PENDING, null, null));
        }
    }

    /** A finished job built from cached results. */
    public static AiJob fromCache(String id, Snapshot cached) {
        AiJob job = new AiJob(id, List.of());
        cached.providers().forEach(p -> job.providers.put(p.id(), p));
        job.results.addAll(cached.results());
        return job;
    }

    /** Runs once, inside the job's lock, when the last provider finishes (before waiters wake up). */
    public synchronized void onDone(Consumer<Snapshot> callback) {
        this.onDone = callback;
    }

    private void fireIfDone() {
        if (!doneFired && isDone()) {
            doneFired = true;
            onDone.accept(snapshot());
        }
    }

    public String id() {
        return id;
    }

    public Instant createdAt() {
        return createdAt;
    }

    /** Dishes saved from earlier AI answers, shown right away. */
    public synchronized void addSaved(List<Item> items) {
        for (Item i : items) {
            if (dishNames.add(normalize(i.suggestion().dish().name()))) {
                results.add(i);
            }
        }
        notifyAll();
    }

    /** Adds a provider's dishes, skipping ones another provider already suggested. */
    public synchronized void succeeded(AiProvider p, long ms, List<SuggestionDto> suggestions) {
        int added = 0;
        for (SuggestionDto s : suggestions) {
            if (dishNames.add(normalize(s.dish().name()))) {
                results.add(new Item(p.id(), p.label(), s));
                added++;
            }
        }
        providers.put(p.id(), new ProviderState(p.id(), p.label(),
                added > 0 ? Status.DONE : Status.FAILED, ms, added > 0 ? null : "مفيش اقتراحات جديدة"));
        fireIfDone();
        notifyAll();
    }

    public synchronized void failed(AiProvider p, long ms, String message) {
        providers.put(p.id(), new ProviderState(p.id(), p.label(), Status.FAILED, ms, message));
        fireIfDone();
        notifyAll();
    }

    public synchronized boolean isDone() {
        return providers.values().stream().noneMatch(s -> s.status() == Status.PENDING);
    }

    public synchronized Snapshot snapshot() {
        return new Snapshot(id, isDone(), List.copyOf(providers.values()), List.copyOf(results));
    }

    /** Blocks until every provider finished or the timeout passed (for the old one-shot endpoint). */
    public synchronized Snapshot await(long timeoutMs) throws InterruptedException {
        long end = System.currentTimeMillis() + timeoutMs;
        while (!isDone()) {
            long left = end - System.currentTimeMillis();
            if (left <= 0) {
                break;
            }
            wait(left);
        }
        return snapshot();
    }

    public static String normalize(String name) {
        String n = name == null ? "" : name.replaceAll("[\\s\\u0640]+", "");
        return n.replace('أ', 'ا').replace('إ', 'ا').replace('آ', 'ا').replace('ة', 'ه');
    }
}

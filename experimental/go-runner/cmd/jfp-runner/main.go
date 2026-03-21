package main

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"log"
	"net/http"
	"os"
	"os/exec"
	"path/filepath"
	"sort"
	"strings"
	"sync"
	"time"
)

type jobStatus string

const (
	statusQueued  jobStatus = "queued"
	statusRunning jobStatus = "running"
	statusDone    jobStatus = "done"
	statusFailed  jobStatus = "failed"
)

type createJobRequest struct {
	Model   string   `json:"model"`
	Args    []string `json:"args"`
	RunName string   `json:"run_name"`
}

type job struct {
	ID              string    `json:"id"`
	Model           string    `json:"model"`
	Args            []string  `json:"args"`
	RunName         string    `json:"run_name"`
	Status          jobStatus `json:"status"`
	CreatedAt       time.Time `json:"created_at"`
	StartedAt       time.Time `json:"started_at,omitempty"`
	FinishedAt      time.Time `json:"finished_at,omitempty"`
	DurationMs      int64     `json:"duration_ms,omitempty"`
	ExitCode        int       `json:"exit_code"`
	Output          string    `json:"output,omitempty"`
	OutputTruncated bool      `json:"output_truncated,omitempty"`
	Error           string    `json:"error,omitempty"`
}

type jobStore struct {
	mu   sync.RWMutex
	jobs map[string]*job
}

func newJobStore() *jobStore {
	return &jobStore{jobs: make(map[string]*job)}
}

func (s *jobStore) upsert(j *job) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.jobs[j.ID] = j
}

func (s *jobStore) get(id string) (*job, bool) {
	s.mu.RLock()
	defer s.mu.RUnlock()
	j, ok := s.jobs[id]
	if !ok {
		return nil, false
	}
	copy := *j
	return &copy, true
}

func (s *jobStore) list() []*job {
	s.mu.RLock()
	defer s.mu.RUnlock()
	out := make([]*job, 0, len(s.jobs))
	for _, j := range s.jobs {
		copy := *j
		out = append(out, &copy)
	}
	sort.Slice(out, func(i, j int) bool {
		return out[i].CreatedAt.After(out[j].CreatedAt)
	})
	return out
}

type server struct {
	store          *jobStore
	repoRoot       string
	jobTimeout     time.Duration
	maxOutputBytes int
}

var allowedModels = map[string]struct{}{
	"random_walk":       {},
	"gamblers_ruin":     {},
	"viral_trend":       {},
	"wait_time":         {},
	"markov_chain":      {},
	"branching_process": {},
	"bayesian_update":   {},
	"data_ingest":       {},
	"secretary_theorem": {},
	"coupon_collector":  {},
}

func main() {
	repoRoot, err := detectRepoRoot()
	if err != nil {
		log.Fatalf("failed to detect repo root: %v", err)
	}

	s := &server{
		store:          newJobStore(),
		repoRoot:       repoRoot,
		jobTimeout:     durationFromEnv("JFP_RUNNER_JOB_TIMEOUT_SECONDS", 900),
		maxOutputBytes: intFromEnv("JFP_RUNNER_MAX_OUTPUT_BYTES", 200000),
	}

	mux := http.NewServeMux()
	mux.HandleFunc("GET /health", s.handleHealth)
	mux.HandleFunc("GET /jobs", s.handleListJobs)
	mux.HandleFunc("POST /jobs", s.handleCreateJob)
	mux.HandleFunc("GET /jobs/", s.handleGetJob)

	addr := ":8088"
	log.Printf("go-runner listening on %s (repoRoot=%s, timeout=%s, maxOutputBytes=%d)", addr, repoRoot, s.jobTimeout, s.maxOutputBytes)
	if err := http.ListenAndServe(addr, mux); err != nil {
		log.Fatal(err)
	}
}

func intFromEnv(key string, fallback int) int {
	v := strings.TrimSpace(os.Getenv(key))
	if v == "" {
		return fallback
	}
	var parsed int
	if _, err := fmt.Sscanf(v, "%d", &parsed); err != nil || parsed <= 0 {
		return fallback
	}
	return parsed
}

func durationFromEnv(key string, fallbackSeconds int) time.Duration {
	seconds := intFromEnv(key, fallbackSeconds)
	return time.Duration(seconds) * time.Second
}

func detectRepoRoot() (string, error) {
	cwd, err := os.Getwd()
	if err != nil {
		return "", err
	}

	candidate := cwd
	for i := 0; i < 8; i++ {
		if _, err := os.Stat(filepath.Join(candidate, "Project.toml")); err == nil {
			return candidate, nil
		}
		next := filepath.Dir(candidate)
		if next == candidate {
			break
		}
		candidate = next
	}
	return "", errors.New("Project.toml not found while walking up from current directory")
}

func (s *server) handleHealth(w http.ResponseWriter, _ *http.Request) {
	writeJSON(w, http.StatusOK, map[string]string{"status": "ok"})
}

func (s *server) handleListJobs(w http.ResponseWriter, _ *http.Request) {
	writeJSON(w, http.StatusOK, s.store.list())
}

func (s *server) handleGetJob(w http.ResponseWriter, r *http.Request) {
	id := strings.TrimPrefix(r.URL.Path, "/jobs/")
	if id == "" {
		writeErr(w, http.StatusBadRequest, "missing job id")
		return
	}
	j, ok := s.store.get(id)
	if !ok {
		writeErr(w, http.StatusNotFound, "job not found")
		return
	}
	writeJSON(w, http.StatusOK, j)
}

func (s *server) handleCreateJob(w http.ResponseWriter, r *http.Request) {
	var req createJobRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeErr(w, http.StatusBadRequest, "invalid JSON body")
		return
	}
	if err := validateCreateJobRequest(req); err != nil {
		writeErr(w, http.StatusBadRequest, err.Error())
		return
	}

	id := fmt.Sprintf("job-%d", time.Now().UnixNano())
	j := &job{
		ID:        id,
		Model:     strings.TrimSpace(req.Model),
		Args:      req.Args,
		RunName:   strings.TrimSpace(req.RunName),
		Status:    statusQueued,
		CreatedAt: time.Now().UTC(),
	}
	s.store.upsert(j)

	go s.runJob(j)
	writeJSON(w, http.StatusAccepted, j)
}

func validateCreateJobRequest(req createJobRequest) error {
	model := strings.TrimSpace(req.Model)
	if model == "" {
		return errors.New("model is required")
	}
	if _, ok := allowedModels[model]; !ok {
		return fmt.Errorf("unsupported model %q", req.Model)
	}
	if len(req.Args) > 32 {
		return errors.New("too many args; maximum is 32")
	}
	for _, a := range req.Args {
		if len(a) > 128 {
			return errors.New("argument length exceeds 128 characters")
		}
	}
	if req.RunName != "" {
		r := strings.TrimSpace(req.RunName)
		if len(r) > 64 {
			return errors.New("run_name length exceeds 64 characters")
		}
		for _, ch := range r {
			if (ch >= 'a' && ch <= 'z') || (ch >= 'A' && ch <= 'Z') || (ch >= '0' && ch <= '9') || ch == '_' || ch == '-' || ch == '.' {
				continue
			}
			return errors.New("run_name may only contain letters, numbers, underscore, dash, and dot")
		}
	}
	return nil
}

func (s *server) runJob(j *job) {
	j.Status = statusRunning
	j.StartedAt = time.Now().UTC()
	s.store.upsert(j)

	args := []string{"--project=.", "src/start.jl", j.Model}
	args = append(args, j.Args...)
	if j.RunName != "" {
		args = append(args, "--name", j.RunName)
	}

	ctx, cancel := context.WithTimeout(context.Background(), s.jobTimeout)
	defer cancel()

	cmd := exec.CommandContext(ctx, "julia", args...)
	cmd.Dir = s.repoRoot
	out, err := cmd.CombinedOutput()

	if len(out) > s.maxOutputBytes {
		j.Output = string(out[:s.maxOutputBytes]) + "\n... [truncated by go-runner]"
		j.OutputTruncated = true
	} else {
		j.Output = string(out)
	}
	j.FinishedAt = time.Now().UTC()
	j.DurationMs = j.FinishedAt.Sub(j.StartedAt).Milliseconds()

	if err != nil {
		if errors.Is(ctx.Err(), context.DeadlineExceeded) {
			j.Status = statusFailed
			j.ExitCode = -1
			j.Error = fmt.Sprintf("job timed out after %s", s.jobTimeout)
			s.store.upsert(j)
			return
		}
		j.Status = statusFailed
		j.Error = err.Error()
		if exitErr, ok := err.(*exec.ExitError); ok {
			j.ExitCode = exitErr.ExitCode()
		} else {
			j.ExitCode = -1
		}
	} else {
		j.Status = statusDone
		j.ExitCode = 0
	}
	s.store.upsert(j)
}

func writeErr(w http.ResponseWriter, code int, message string) {
	writeJSON(w, code, map[string]string{"error": message})
}

func writeJSON(w http.ResponseWriter, code int, v any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(code)
	_ = json.NewEncoder(w).Encode(v)
}

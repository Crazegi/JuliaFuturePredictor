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
	ID         string    `json:"id"`
	Model      string    `json:"model"`
	Args       []string  `json:"args"`
	RunName    string    `json:"run_name"`
	Status     jobStatus `json:"status"`
	CreatedAt  time.Time `json:"created_at"`
	StartedAt  time.Time `json:"started_at,omitempty"`
	FinishedAt time.Time `json:"finished_at,omitempty"`
	ExitCode   int       `json:"exit_code"`
	Output     string    `json:"output,omitempty"`
	Error      string    `json:"error,omitempty"`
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
	return out
}

type server struct {
	store    *jobStore
	repoRoot string
}

func main() {
	repoRoot, err := detectRepoRoot()
	if err != nil {
		log.Fatalf("failed to detect repo root: %v", err)
	}

	s := &server{store: newJobStore(), repoRoot: repoRoot}
	mux := http.NewServeMux()
	mux.HandleFunc("GET /health", s.handleHealth)
	mux.HandleFunc("GET /jobs", s.handleListJobs)
	mux.HandleFunc("POST /jobs", s.handleCreateJob)
	mux.HandleFunc("GET /jobs/", s.handleGetJob)

	addr := ":8088"
	log.Printf("go-runner listening on %s (repoRoot=%s)", addr, repoRoot)
	if err := http.ListenAndServe(addr, mux); err != nil {
		log.Fatal(err)
	}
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
	if strings.TrimSpace(req.Model) == "" {
		writeErr(w, http.StatusBadRequest, "model is required")
		return
	}

	id := fmt.Sprintf("job-%d", time.Now().UnixNano())
	j := &job{
		ID:        id,
		Model:     req.Model,
		Args:      req.Args,
		RunName:   req.RunName,
		Status:    statusQueued,
		CreatedAt: time.Now().UTC(),
	}
	s.store.upsert(j)

	go s.runJob(context.Background(), j)
	writeJSON(w, http.StatusAccepted, j)
}

func (s *server) runJob(ctx context.Context, j *job) {
	j.Status = statusRunning
	j.StartedAt = time.Now().UTC()
	s.store.upsert(j)

	args := []string{"--project=.", "src/start.jl", j.Model}
	args = append(args, j.Args...)
	if strings.TrimSpace(j.RunName) != "" {
		args = append(args, "--name", j.RunName)
	}

	cmd := exec.CommandContext(ctx, "julia", args...)
	cmd.Dir = s.repoRoot
	out, err := cmd.CombinedOutput()

	j.Output = string(out)
	j.FinishedAt = time.Now().UTC()

	if err != nil {
		j.Status = statusFailed
		j.Error = err.Error()
		if exitErr, ok := err.(*exec.ExitError); ok {
			j.ExitCode = exitErr.ExitCode()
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

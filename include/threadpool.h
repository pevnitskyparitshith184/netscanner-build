#ifndef THREADPOOL_H
#define THREADPOOL_H

#ifndef NETSCANNER_NO_PTHREAD
#include <pthread.h>
#endif

#include "scanner.h"

typedef struct Task {
    const char *ip;
    int port;
    int timeout_ms;
    int udp;
    PortResult *result;
    struct Task *next;
} Task;

typedef struct {
#ifndef NETSCANNER_NO_PTHREAD
    pthread_t *threads;
    pthread_mutex_t lock;
    pthread_cond_t notify;
#endif
    int thread_count;

    Task *queue_head;
    Task *queue_tail;
    int queue_size;

    int shutdown;
    int completed;
    int total;
} ThreadPool;

ThreadPool* threadpool_create(int thread_count);
void threadpool_add(ThreadPool *pool, const char *ip, int port, int timeout_ms, int udp, PortResult *result);
void threadpool_wait(ThreadPool *pool);
void threadpool_destroy(ThreadPool *pool);

#endif
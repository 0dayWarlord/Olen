/*olen http runtime - c-based http server adapter
 *provides a simple http server that integrates with cobol
 *
 *compilation:
 *  gcc -c olen_http_runtime.c -o olen_http_runtime.o
 *
 *linking with cobol:
 *  cobc -x -free your-app.cbl olen/*.cbl olen_http_runtime.o -I olen
 *
 *usage:
 *  ./your-app [port]
 */

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <errno.h>
#include <signal.h>

#ifdef _WIN32
    #include <winsock2.h>
    #include <ws2tcpip.h>
    #pragma comment(lib, "ws2_32.lib")
    #define SOCKET_ERROR_CODE WSAGetLastError()
    #define close closesocket
#else
    #include <sys/socket.h>
    #include <netinet/in.h>
    #include <arpa/inet.h>
    #define SOCKET_ERROR_CODE errno
    typedef int SOCKET;
    #define INVALID_SOCKET -1
    #define SOCKET_ERROR -1
#endif

#define BUFFER_SIZE 10000
#define MAX_CLIENTS 10

/*structure to pass request data to cobol*/
/*packed to match cobol memory layout exactly*/
#pragma pack(1)
typedef struct {
    char method[11];
    char path[501];
    char query_string[1001];
    char headers[2000];
    char body[10001];
    int body_length;
    int request_length;
    char request_buffer[10001];
} olen_request_t;

/*structure to receive response from cobol*/
/*packed to match cobol memory layout exactly*/
typedef struct {
    int status;
    char headers[2000];
    char body[10001];
    int body_length;
    char response_buffer[10001];
} olen_response_t;
#pragma pack()

/*external cobol entry points*/
extern void cob_init(int, char**);
extern void INIT_OLEN(void);
extern void OLEN_HANDLE_REQUEST(olen_request_t *req, olen_response_t *resp);

/*global server socket for cleanup*/
static SOCKET server_fd = INVALID_SOCKET;
static volatile int keep_running = 1;
static volatile int processing_request = 0;

/*signal handler for graceful shutdown*/
void signal_handler(int signum) {
    (void)signum; /* suppress unused parameter warning */
    /* Just set the flag - don't interrupt COBOL */
    if (keep_running) {
        keep_running = 0;
        if (processing_request) {
            /* Write directly to stderr to avoid buffering issues in signal handler */
            const char *msg = "\nShutdown requested, will stop after current request completes...\n";
            write(STDERR_FILENO, msg, strlen(msg));
        }
    }
}

/*parse http request line (get /path http/1.1)*/
void parse_request_line(const char *buffer, olen_request_t *req) {
    char *line_end = strstr(buffer, "\r\n");
    if (!line_end) return;
    
    char line[1024];
    int line_len = line_end - buffer;
    if (line_len >= sizeof(line)) line_len = sizeof(line) - 1;
    strncpy(line, buffer, line_len);
    line[line_len] = '\0';
    
    /*parse method, path, and version*/
    char *space1 = strchr(line, ' ');
    if (!space1) return;
    *space1 = '\0';
    strncpy(req->method, line, sizeof(req->method) - 1);
    
    char *space2 = strchr(space1 + 1, ' ');
    if (!space2) return;
    *space2 = '\0';
    
    /*split path and query string*/
    char *question = strchr(space1 + 1, '?');
    if (question) {
        *question = '\0';
        strncpy(req->path, space1 + 1, sizeof(req->path) - 1);
        strncpy(req->query_string, question + 1, sizeof(req->query_string) - 1);
    } else {
        strncpy(req->path, space1 + 1, sizeof(req->path) - 1);
    }
}

/*main http server*/
int main(int argc, char *argv[]) {
    SOCKET client_fd;
    struct sockaddr_in server_addr, client_addr;
    socklen_t client_len = sizeof(client_addr);
    int port = 8080;
    char buffer[BUFFER_SIZE];
    int bytes_read;
    
#ifdef _WIN32
    /*initialize winsock on windows*/
    WSADATA wsa_data;
    if (WSAStartup(MAKEWORD(2, 2), &wsa_data) != 0) {
        fprintf(stderr, "WSAStartup failed\n");
        return 1;
    }
#endif
    
    /*setup signal handlers with SA_RESTART to avoid interrupting COBOL*/
    #ifdef _WIN32
    signal(SIGINT, signal_handler);
    signal(SIGTERM, signal_handler);
    #else
    struct sigaction sa;
    memset(&sa, 0, sizeof(sa));
    sa.sa_handler = signal_handler;
    sa.sa_flags = SA_RESTART;  /* automatically restart interrupted system calls */
    sigemptyset(&sa.sa_mask);
    sigaction(SIGINT, &sa, NULL);
    sigaction(SIGTERM, &sa, NULL);
    #endif
    
    /*parse port from command line if provided*/
    if (argc > 1) {
        port = atoi(argv[1]);
    }
    
    /*initialize cobol runtime*/
    cob_init(argc, argv);
    
    /*initialize cobol framework*/
    printf("Initializing Olen framework...\n");
    processing_request = 1;  /* prevent interruption during init */
    INIT_OLEN();
    processing_request = 0;
    
    /*create socket*/
    server_fd = socket(AF_INET, SOCK_STREAM, 0);
    if (server_fd == INVALID_SOCKET) {
        fprintf(stderr, "socket failed: %d\n", SOCKET_ERROR_CODE);
        return 1;
    }
    
    /*set socket options*/
    int opt = 1;
    if (setsockopt(server_fd, SOL_SOCKET, SO_REUSEADDR, (char*)&opt, sizeof(opt)) < 0) {
        fprintf(stderr, "setsockopt failed: %d\n", SOCKET_ERROR_CODE);
        close(server_fd);
        return 1;
    }
    
    /*set receive timeout so accept() doesn't block forever*/
    #ifdef _WIN32
    DWORD timeout = 1000; /* 1 second */
    setsockopt(server_fd, SOL_SOCKET, SO_RCVTIMEO, (char*)&timeout, sizeof(timeout));
    #else
    struct timeval tv;
    tv.tv_sec = 1;
    tv.tv_usec = 0;
    setsockopt(server_fd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
    #endif
    
    /*bind socket*/
    memset(&server_addr, 0, sizeof(server_addr));
    server_addr.sin_family = AF_INET;
    server_addr.sin_addr.s_addr = INADDR_ANY;
    server_addr.sin_port = htons(port);
    
    if (bind(server_fd, (struct sockaddr *)&server_addr, sizeof(server_addr)) < 0) {
        fprintf(stderr, "bind failed: %d\n", SOCKET_ERROR_CODE);
        close(server_fd);
        return 1;
    }
    
    /*listen*/
    if (listen(server_fd, MAX_CLIENTS) < 0) {
        fprintf(stderr, "listen failed: %d\n", SOCKET_ERROR_CODE);
        close(server_fd);
        return 1;
    }
    
    printf("✓ Olen HTTP Server listening on http://localhost:%d\n", port);
    printf("  Press Ctrl+C to stop\n\n");
    
    /*main server loop*/
    while (keep_running) {
        /*accept connection (with 1 second timeout)*/
        client_fd = accept(server_fd, (struct sockaddr *)&client_addr, &client_len);
        if (client_fd == INVALID_SOCKET) {
            #ifdef _WIN32
            /* WSAETIMEDOUT or WSAEWOULDBLOCK means timeout - check keep_running and continue */
            if (SOCKET_ERROR_CODE == WSAETIMEDOUT || SOCKET_ERROR_CODE == WSAEWOULDBLOCK) {
                continue;
            }
            if (SOCKET_ERROR_CODE == WSAEINTR || SOCKET_ERROR_CODE == WSAEINVAL) continue;
            #else
            /* EAGAIN/EWOULDBLOCK means timeout - check keep_running and continue */
            if (SOCKET_ERROR_CODE == EAGAIN || SOCKET_ERROR_CODE == EWOULDBLOCK) {
                continue;
            }
            if (SOCKET_ERROR_CODE == EINTR || SOCKET_ERROR_CODE == EBADF || SOCKET_ERROR_CODE == EINVAL) continue;
            #endif
            if (keep_running) {
                fprintf(stderr, "accept failed: %d\n", SOCKET_ERROR_CODE);
            }
            break;
        }
        
        if (!keep_running) {
            close(client_fd);
            break;
        }
        
        /*get client ip for logging*/
        char client_ip[INET_ADDRSTRLEN];
        inet_ntop(AF_INET, &client_addr.sin_addr, client_ip, sizeof(client_ip));
        
        /*read http request*/
        bytes_read = recv(client_fd, buffer, BUFFER_SIZE - 1, 0);
        if (bytes_read <= 0) {
            if (bytes_read < 0) {
                fprintf(stderr, "recv failed: %d\n", SOCKET_ERROR_CODE);
            }
            close(client_fd);
            continue;
        }
        
        buffer[bytes_read] = '\0';
        
        /*prepare request structure for cobol*/
        olen_request_t req;
        olen_response_t resp;
        
        memset(&req, 0, sizeof(req));
        memset(&resp, 0, sizeof(resp));
        
        /*parse http request line*/
        parse_request_line(buffer, &req);
        
        /*copy full request buffer for cobol processing*/
        strncpy(req.request_buffer, buffer, sizeof(req.request_buffer) - 1);
        req.request_length = bytes_read;
        
        /*log request*/
        printf("→ %s %s from %s\n", req.method, req.path, client_ip);
        
        /*set flag that we're processing - signal handler won't interrupt*/
        processing_request = 1;
        
        /*call cobol handler*/
        OLEN_HANDLE_REQUEST(&req, &resp);
        
        /*done processing*/
        processing_request = 0;
        
        /*check if we should shutdown after completing request*/
        if (!keep_running) {
            printf("Shutdown requested, finishing current request...\n");
            close(client_fd);
            break;
        }
        
        /*send response*/
        if (resp.response_buffer[0] != '\0') {
            int sent = send(client_fd, resp.response_buffer, strlen(resp.response_buffer), 0);
            if (sent < 0) {
                fprintf(stderr, "send failed: %d\n", SOCKET_ERROR_CODE);
            }
            printf("← %d (%d bytes)\n", resp.status, sent);
        } else {
            /*build minimal response if cobol didn't provide one*/
            char http_response[2000];
            const char *status_text = "OK";
            
            if (resp.status == 404) status_text = "Not Found";
            else if (resp.status == 400) status_text = "Bad Request";
            else if (resp.status == 500) status_text = "Internal Server Error";
            else if (resp.status == 201) status_text = "Created";
            
            int body_len = resp.body_length > 0 ? resp.body_length : strlen(resp.body);
            
            snprintf(http_response, sizeof(http_response),
                    "HTTP/1.1 %d %s\r\n"
                    "Content-Type: text/plain\r\n"
                    "Content-Length: %d\r\n"
                    "Connection: close\r\n"
                    "\r\n"
                    "%s",
                    resp.status > 0 ? resp.status : 200,
                    status_text,
                    body_len,
                    resp.body);
            
            int sent = send(client_fd, http_response, strlen(http_response), 0);
            if (sent < 0) {
                fprintf(stderr, "send failed: %d\n", SOCKET_ERROR_CODE);
            }
            printf("← %d %s (%d bytes)\n", resp.status > 0 ? resp.status : 200, status_text, sent);
        }
        
        close(client_fd);
    }
    
    /*cleanup*/
    printf("\nShutting down Olen server...\n");
    if (server_fd != INVALID_SOCKET) {
        close(server_fd);
        server_fd = INVALID_SOCKET;
    }
    
#ifdef _WIN32
    WSACleanup();
#endif
    
    printf("Olen server stopped.\n");
    return 0;
}


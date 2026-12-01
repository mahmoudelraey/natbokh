package sa.natbokh.api.web;

import org.springframework.http.HttpStatus;
import org.springframework.http.ProblemDetail;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import sa.natbokh.api.ai.AiQuotaExceededException;

/** 429 with an Arabic message when the phone used today's AI requests. */
@RestControllerAdvice
public class AiQuotaExceptionHandler {

    @ExceptionHandler(AiQuotaExceededException.class)
    public ProblemDetail quota(AiQuotaExceededException ex) {
        ProblemDetail p = ProblemDetail.forStatusAndDetail(HttpStatus.TOO_MANY_REQUESTS, ex.getMessage());
        p.setProperty("limitReached", true);
        return p;
    }
}
